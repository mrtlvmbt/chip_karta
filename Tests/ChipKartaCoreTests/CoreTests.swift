import Foundation
import XCTest
@testable import ChipKartaCore

private final class FakeCard: CardChannel {
    var files: [Int: [UInt8]] = [:]
    var aid = "SERRP"
    /// Answer 6Cxx first, as T=0 cards do.
    var wrongLengthFirst = false
    private var current: [UInt8] = []

    func transmit(_ c: [UInt8]) throws -> [UInt8] {
        switch (c[1], c[2]) {
        case (0xA4, 0x04):
            let name = String(decoding: c[10..<15], as: UTF8.self)
            return name == aid ? [0x90, 0x00] : [0x6A, 0x82]
        case (0xA4, _):
            guard let file = files[Int(c[5]) << 8 | Int(c[6])] else { return [0x6A, 0x82] }
            current = file
            return [0x90, 0x00]
        case (0xB0, _):
            if wrongLengthFirst, c[4] > 0x10 { return [0x6C, 0x10] }
            let start = min(Int(c[2]) << 8 | Int(c[3]), current.count)
            return current[start..<min(start + Int(c[4]), current.count)] + [0x90, 0x00]
        default:
            return [0x6D, 0x00]
        }
    }
}

private func tlv(_ tag: Int, _ value: [UInt8]) -> [UInt8] {
    [UInt8(tag & 0xFF), UInt8(tag >> 8), UInt8(value.count & 0xFF), UInt8(value.count >> 8)] + value
}

private func file(_ fields: [(Int, String)]) -> [UInt8] {
    tlv(1, fields.flatMap { tlv($0.0, Array($0.1.utf8)) })
}

private let jpeg: [UInt8] = [0xFF, 0xD8, 0xFF, 0xE0] + (0..<40_000).map { UInt8($0 * 7 & 0xFF) }

private func sampleCard() -> FakeCard {
    let card = FakeCard()
    card.files = [
        0x0F02: file([(1546, "123"), (1547, "RP"), (1550, "31122027")]),
        0x0F03: file([(1559, "Петровић"), (1566, "01021990"), (1582, "RAD\0")]),
        0x0F04: file([(1570, "NOVI SAD"), (1571, "MAIN"), (1572, "5"), (1578, "9")]),
        0x0F06: tlv(1, tlv(2, jpeg)),
    ]
    return card
}

/// Approximate widths are enough to test the layout logic.
private func approximateWidth(_ text: String, _ size: Double) -> Double { Double(text.count) * size * 0.55 }

final class CoreTests: XCTestCase {
    func testReadsTextAndPhoto() throws {
        for wrongLength in [false, true] {
            let card = sampleCard()
            card.wrongLengthFirst = wrongLength
            let d = try CardReader(channel: card).read()
            XCTAssertEqual(d.kind, .residencePermit)
            XCTAssertEqual(d.surname, "Петровић")
            XCTAssertEqual(d.dateOfBirth, "01.02.1990.")
            XCTAssertEqual(d.expiryDate, "31.12.2027.")
            XCTAssertEqual(d.purposeOfStay, "RAD")
            XCTAssertEqual(d.fullAddress, "NOVI SAD, MAIN 5/9")
            XCTAssertEqual(d.photo, Data(jpeg))
            XCTAssertEqual(d.warnings, [])
        }
    }

    func testPhotoProblemsKeepText() throws {
        let card = sampleCard()
        card.files[0x0F06] = nil
        var d = try CardReader(channel: card).read()
        XCTAssertEqual(d.surname, "Петровић")
        XCTAssertEqual(d.warnings, [.photoUnreadable(detail: "SELECT 0F06: 6A82")])

        card.files[0x0F06] = tlv(1, [1, 2, 3])
        d = try CardReader(channel: card).read()
        XCTAssertNil(d.photo)
        XCTAssertEqual(d.warnings, [.photoUnknownFormat(detail: "3 B: 01 02 03")])
    }

    func testTruncatedFileIsReported() throws {
        let card = sampleCard()
        card.files[0x0F06]?.removeLast(100)
        let d = try CardReader(channel: card).read()
        XCTAssertEqual(d.warnings, [.photoUnreadable(detail: "0F06: -100 B")])
    }

    func testUnsupportedCard() {
        let card = sampleCard()
        card.aid = "OTHER"
        XCTAssertThrowsError(try CardReader(channel: card).read()) {
            XCTAssertEqual($0 as? CardError, .unsupportedCard)
        }
    }

    func testBrokenTLVDoesNotCrash() {
        XCTAssertEqual(parseTLV([1, 0, 255, 255, 1]), [:])
        XCTAssertEqual(parseTLV([1]), [:])
        XCTAssertEqual(formatDate("01010000"), "Nije dostupan")
        XCTAssertEqual(formatDate("1990"), "1990")
    }

    func testTransliteration() {
        XCTAssertEqual(latin("Држављанство: ЧИТАЧ, Његош, џеп"), "Državljanstvo: ČITAČ, Njegoš, džep")
    }

    func testFormFitsThePageForEveryKind() {
        for kind in [CardDocument.Kind.residencePermit, .foreignerID, .citizenID] {
            for cyrillic in [false, true] {
                var d = CardDocument.sample
                d.kind = kind
                d.note = String(repeating: "DUGAČKA NAPOMENA ", count: 12)
                let form = PrintForm(d, cyrillic: cyrillic, printDate: Date(), measure: approximateWidth)
                for case let .text(text, x, y, size, _) in form.commands {
                    XCTAssertLessThan(y, PrintForm.pageHeight - 10, text)
                    XCTAssertLessThan(x + approximateWidth(text, size) * 0.98, PrintForm.pageWidth, text)
                }
            }
        }
    }

    func testTranslationsMatch() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        func strings(_ language: String) throws -> [String: String] {
            let url = root.appendingPathComponent("Resources/\(language).lproj/Localizable.strings")
            var result: [String: String] = [:]
            for line in try String(contentsOf: url, encoding: .utf8).split(separator: "\n") {
                let parts = line.components(separatedBy: "\" = \"")
                XCTAssertEqual(parts.count, 2, String(line))
                XCTAssertTrue(line.hasPrefix("\"") && line.hasSuffix("\";"), String(line))
                result[String(parts[0].dropFirst())] = String(parts[1].dropLast(2))
            }
            return result
        }
        let english = try strings("en")
        for language in ["sr-Latn", "sr", "ru"] {
            let other = try strings(language)
            XCTAssertEqual(Set(other.keys), Set(english.keys), language)
            for (key, value) in english {
                XCTAssertEqual(value.contains("%@"), other[key]?.contains("%@"), "\(language) \(key)")
            }
        }

        // Every key used in the code must exist.
        let sources = root.appendingPathComponent("Sources/ChipKarta")
        let key = try NSRegularExpression(
            pattern: "\"((?:app|status|error|warning|action|view|menu|section|field|photo)\\.[A-Za-z.]+)\"")
        for name in try FileManager.default.contentsOfDirectory(atPath: sources.path) where name.hasSuffix(".swift") {
            let code = try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
            for match in key.matches(in: code, range: NSRange(code.startIndex..., in: code)) {
                let used = String(code[Range(match.range(at: 1), in: code)!])
                XCTAssertNotNil(english[used], "\(name): \(used)")
            }
        }
    }

    /// Writes the drawing commands to a file for an external renderer. Off by default.
    func testDumpForm() throws {
        guard let path = ProcessInfo.processInfo.environment["DUMP_FORM"] else { return }
        let form = PrintForm(.sample, cyrillic: ProcessInfo.processInfo.environment["CYR"] != nil, printDate: Date()) { Double($0.count) * $1 * 0.5 }
        try form.commands.map { "\($0)" }.joined(separator: "\n").write(toFile: path, atomically: true, encoding: .utf8)
    }
}
