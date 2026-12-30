import ChipKartaCore
import CPCSC
import Foundation

struct SmartCardError: Error, CustomStringConvertible {
    let code: Int64
    var description: String { "PC/SC " + String(format: "%08X", UInt32(truncatingIfNeeded: code)) }
}

enum SmartCard {
    static func readers() throws -> [String] {
        var buffer = [CChar](repeating: 0, count: 4096)
        var length = UInt32(buffer.count)
        try check(cpcsc_readers(&buffer, &length))
        return buffer.prefix(Int(length))
            .split(separator: 0)
            .map { String(decoding: $0.map { UInt8(bitPattern: $0) }, as: UTF8.self) }
    }

    static func isCardPresent(in reader: String) -> Bool {
        var present: Int32 = 0
        return cpcsc_card_present(reader, &present) == 0 && present == 1
    }

    static func readDocument(from reader: String) throws -> CardDocument {
        var card = cpcsc_card()
        try check(cpcsc_open(reader, &card))
        defer { cpcsc_close(&card) }
        return try CardReader(channel: Channel(card: card)).read()
    }

    fileprivate static func check(_ code: Int64) throws {
        if code != 0 { throw SmartCardError(code: code) }
    }

    private struct Channel: CardChannel {
        let card: cpcsc_card

        func transmit(_ command: [UInt8]) throws -> [UInt8] {
            var card = card
            var response = [UInt8](repeating: 0, count: 65538)
            var length = UInt32(response.count)
            try SmartCard.check(cpcsc_transmit(&card, command, UInt32(command.count), &response, &length))
            return Array(response.prefix(Int(length)))
        }
    }
}
