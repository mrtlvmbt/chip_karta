import Foundation

/// Sends one command to the card and returns the raw response with the status word.
public protocol CardChannel {
    func transmit(_ command: [UInt8]) throws -> [UInt8]
}

public enum CardError: Error, Equatable {
    case unsupportedCard
    case badResponse
    case status(command: String, code: UInt16)
    case truncated(file: String, missing: Int)

    /// Technical details, the same in every language. Contains no personal data.
    public var detail: String {
        switch self {
        case .unsupportedCard: return "unsupported card"
        case .badResponse: return "bad response"
        case let .status(command, code): return "\(command): \(hex(code))"
        case let .truncated(file, missing): return "\(file): -\(missing) B"
        }
    }
}

private func hex(_ value: UInt16) -> String {
    String(format: "%04X", Int(value))
}

/// Reads the open (no PIN) files of Serbian identity cards. Never writes to the card.
public struct CardReader {
    private static let applets: [(aid: String, kind: CardDocument.Kind)] = [
        ("SERRP", .residencePermit),
        ("SERIF", .foreignerID),
        ("SERID", .citizenID),
    ]

    private enum File: UInt16 {
        case document = 0x0F02
        case personal = 0x0F03
        case residence = 0x0F04
        case photo = 0x0F06
    }

    private let channel: CardChannel

    public init(channel: CardChannel) {
        self.channel = channel
    }

    public func read() throws -> CardDocument {
        var result = CardDocument()
        result.kind = try selectApplet()

        let doc = fields(.document, &result.warnings)
        let person = fields(.personal, &result.warnings)
        let address = fields(.residence, &result.warnings)
        if doc.isEmpty && person.isEmpty {
            throw CardError.badResponse
        }

        if let kind = CardDocument.Kind(rawValue: doc[1547] ?? "") { result.kind = kind }
        result.documentNumber = doc[1546] ?? ""
        result.issuingDate = formatDate(doc[1549] ?? "")
        result.expiryDate = formatDate(doc[1550] ?? "")
        result.issuer = doc[1551] ?? ""
        result.documentName = doc[1682] ?? ""

        result.personalNumber = person[1558] ?? ""
        result.surname = person[1559] ?? ""
        result.givenName = person[1560] ?? ""
        result.parentName = person[1561] ?? ""
        result.sex = person[1562] ?? ""
        result.placeOfBirth = person[1563] ?? ""
        result.communityOfBirth = person[1564] ?? ""
        result.stateOfBirth = person[1565] ?? ""
        result.dateOfBirth = formatDate(person[1566] ?? "")
        result.nationality = person[1583] ?? ""
        result.purposeOfStay = person[1683] ?? ""
        if result.purposeOfStay.isEmpty { result.purposeOfStay = person[1582] ?? "" }
        result.note = person[1684] ?? ""

        result.state = address[1568] ?? ""
        result.community = address[1569] ?? ""
        result.place = address[1570] ?? ""
        result.street = address[1571] ?? ""
        result.houseNumber = address[1572] ?? ""
        result.houseLetter = address[1573] ?? ""
        result.entrance = address[1574] ?? ""
        result.floor = address[1575] ?? ""
        result.apartment = address[1578] ?? ""
        result.addressDate = formatDate(address[1580] ?? "")
        result.addressLabel = address[1581] ?? ""

        readPhoto(into: &result)
        return result
    }

    // MARK: - Photo

    private func readPhoto(into result: inout CardDocument) {
        do {
            let bytes = try readFile(.photo)
            if let (image, ext) = findImage(in: bytes) {
                result.photo = image
                result.photoExtension = ext
            } else {
                let head = bytes.prefix(16).map { String(format: "%02X", Int($0)) }.joined(separator: " ")
                result.warnings.append(.photoUnknownFormat(detail: "\(bytes.count) B: \(head)"))
            }
        } catch {
            result.warnings.append(.photoUnreadable(detail: describe(error)))
        }
    }

    // MARK: - Files

    private func fields(_ file: File, _ warnings: inout [ReadWarning]) -> [Int: String] {
        do {
            return parseTLV(try readFile(file))
        } catch {
            warnings.append(.incompleteData(detail: describe(error)))
            return [:]
        }
    }

    private func describe(_ error: Error) -> String {
        (error as? CardError)?.detail ?? String(describing: error)
    }

    private func selectApplet() throws -> CardDocument.Kind {
        for (aid, kind) in Self.applets {
            let name: [UInt8] = [0xF3, 0x81, 0x00, 0x00, 0x02] + Array(aid.utf8) + [0x01]
            let (_, code) = try send([0x00, 0xA4, 0x04, 0x00, UInt8(name.count)] + name)
            if code == 0x9000 { return kind }
        }
        throw CardError.unsupportedCard
    }

    /// Returns the file without its 4-byte header.
    private func readFile(_ file: File) throws -> [UInt8] {
        let id = file.rawValue
        let name = hex(id)
        let (_, code) = try send([0x00, 0xA4, 0x08, 0x00, 0x02, UInt8(id >> 8), UInt8(id & 0xFF), 0x04])
        guard code == 0x9000 else { throw CardError.status(command: "SELECT \(name)", code: code) }

        let header = try readBinary(name, offset: 0, count: 4)
        guard header.count == 4 else { throw CardError.truncated(file: name, missing: 4 - header.count) }

        var left = Int(header[2]) | Int(header[3]) << 8
        var offset = 4
        var content: [UInt8] = []
        content.reserveCapacity(left)
        while left > 0 {
            let part = try readBinary(name, offset: offset, count: min(left, 0xFF)).prefix(left)
            guard !part.isEmpty else { throw CardError.truncated(file: name, missing: left) }
            content += part
            offset += part.count
            left -= part.count
        }
        return content
    }

    private func readBinary(_ name: String, offset: Int, count: Int) throws -> [UInt8] {
        guard offset <= 0xFFFF else { throw CardError.truncated(file: name, missing: count) }
        let (data, code) = try send([0x00, 0xB0, UInt8(offset >> 8), UInt8(offset & 0xFF), UInt8(count)])
        // 6282: the end of the file was reached before `count` bytes.
        guard code == 0x9000 || code == 0x6282 else {
            throw CardError.status(command: "READ \(name)+\(offset)", code: code)
        }
        return data
    }

    /// Follows 61xx (more data) and 6Cxx (wrong length) answers used by T=0 cards.
    private func send(_ command: [UInt8]) throws -> ([UInt8], UInt16) {
        var command = command
        var data: [UInt8] = []
        for _ in 0..<64 {
            let response = try channel.transmit(command)
            guard response.count >= 2 else { throw CardError.badResponse }
            let sw1 = response[response.count - 2]
            let sw2 = response[response.count - 1]
            data += response.dropLast(2)
            switch sw1 {
            case 0x61: command = [0x00, 0xC0, 0x00, 0x00, sw2]
            case 0x6C: command = command.dropLast() + [sw2]
            default: return (data, UInt16(sw1) << 8 | UInt16(sw2))
            }
        }
        throw CardError.badResponse
    }
}

/// Tag and length are two little-endian bytes each.
func parseTLV(_ data: [UInt8]) -> [Int: String] {
    var fields: [Int: String] = [:]
    var i = 0
    while i + 4 <= data.count {
        let tag = Int(data[i]) | Int(data[i + 1]) << 8
        let length = Int(data[i + 2]) | Int(data[i + 3]) << 8
        i += 4
        guard i + length <= data.count else { break }
        let text = String(decoding: data[i..<(i + length)], as: UTF8.self)
        fields[tag] = text.trimmingCharacters(in: CharacterSet(charactersIn: "\0").union(.whitespacesAndNewlines))
        i += length
    }
    return fields
}

/// DDMMYYYY to DD.MM.YYYY. as printed on Serbian forms.
func formatDate(_ value: String) -> String {
    let c = Array(value)
    guard c.count == 8 else { return value }
    if c[4] == "0" { return "Nije dostupan" }
    return "\(String(c[0...1])).\(String(c[2...3])).\(String(c[4...7]))."
}

/// Finds the image by its signature, so a different file header can't hide the photo.
func findImage(in data: [UInt8]) -> (Data, String)? {
    let signatures: [(bytes: [UInt8], ext: String)] = [
        ([0xFF, 0xD8, 0xFF], "jpg"),
        ([0x00, 0x00, 0x00, 0x0C, 0x6A, 0x50, 0x20, 0x20], "jp2"),
        ([0xFF, 0x4F, 0xFF, 0x51], "j2k"),
        ([0x89, 0x50, 0x4E, 0x47], "png"),
    ]
    for start in 0..<min(data.count, 512) {
        for signature in signatures where data[start...].starts(with: signature.bytes) {
            return (Data(data[start...]), signature.ext)
        }
    }
    return nil
}
