import Foundation

/// The printed form, described as drawing commands on an A4 page.
///
/// Coordinates are in points from the top left corner; for text `y` is the baseline.
/// The layout follows the printout of the official reader as reproduced by
/// Baš Čelik (MIT, Nikola Ubavić), see THIRD_PARTY_NOTICES.md.
public struct PrintForm: Equatable {
    public enum Command: Equatable {
        case line(y: Double, width: Double)
        case photo(x: Double, y: Double, width: Double, height: Double)
        case text(String, x: Double, y: Double, size: Double, spacing: Double)
    }

    public static let pageWidth = 595.0
    public static let pageHeight = 842.0
    public static let left = 58.8
    public static let right = 535.0

    public private(set) var commands: [Command] = []

    /// - Parameter measure: width of a string set in the form font at the given size.
    public init(_ document: CardDocument, cyrillic: Bool, printDate: Date,
                measure: @escaping (String, Double) -> Double) {
        // Long values wrap. Tighten the rows only when the page would overflow.
        for rowStep in stride(from: 24.67, through: 14.67, by: -1) {
            var builder = Builder(cyrillic: cyrillic, rowStep: rowStep, measure: measure)
            builder.build(document, printDate: printDate)
            commands = builder.commands
            if builder.y <= Self.pageHeight - 18 { break }
        }
    }
}

private struct Builder {
    let cyrillic: Bool
    let rowStep: Double
    let measure: (String, Double) -> Double

    var commands: [PrintForm.Command] = []
    var y = 0.0
    var size = 13.5
    var spacing = -0.2
    var lineWeight = 0.83

    let textLeft = 67.3
    /// Distance from the top of a text line to its baseline, relative to the font size.
    let ascent = 0.7295

    init(cyrillic: Bool, rowStep: Double, measure: @escaping (String, Double) -> Double) {
        self.cyrillic = cyrillic
        self.rowStep = rowStep
        self.measure = measure
    }

    mutating func build(_ d: CardDocument, printDate: Date) {
        let citizen = d.kind == .citizenID
        header(title: citizen ? 68.5 : 64.95, rule: citizen ? 88 : 79.8,
               photo: citizen ? 102.8 : 86, body: citizen ? 276 : 250)

        section(citizen ? "Подаци о грађанину" : "Подаци о странцу")
        for (label, value) in person(d) { row(label, value) }
        y -= rowStep - 16
        rule()
        y += 9
        section("Подаци о документу")
        for (label, value) in documentRows(d) { row(label, value) }
        y -= rowStep - 16
        rule()
        y += 3
        rule()
        y += 9

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "dd.MM.yyyy."
        text(label("Датум штампе: ") + formatter.string(from: printDate), x: textLeft)
        y += 19
        if citizen { y = max(y, 730.6) }
        rule(0.83)

        size = 9
        y += citizen ? 10 : 4
        for note in notes(d.kind) {
            text(label(note), x: PrintForm.left)
            y += 9.7
        }
        if citizen { y += 6 }
        rule()
    }

    private mutating func header(title: Double, rule ruleY: Double, photo: Double, body: Double) {
        y = 59.041
        rule(0.83)
        y = title
        text(label("ЧИТАЧ ЕЛЕКТРОНСКЕ ЛИЧНЕ КАРТЕ: ШТАМПА ПОДАТАКА"), x: textLeft + 1)
        spacing = -0.1
        y = ruleY
        rule()
        commands.append(.photo(x: PrintForm.left, y: photo, width: 119.9, height: 159))
        y = body
        rule(1.08)
        y += 8
        size = 11.1
    }

    private mutating func section(_ title: String) {
        text(label(title), x: textLeft)
        y += 16
        rule()
        y += 9
    }

    private func person(_ d: CardDocument) -> [(String, String)] {
        let address = d.addressLabel == "prebivalište" ? "Пребивалиште:" : "Пребивалиште\nи адреса стана:"
        switch d.kind {
        case .residencePermit:
            return [
                ("Презиме:", d.surname),
                ("Име:", d.givenName),
                ("Држављанство:", d.nationality),
                ("Датум рођења:", d.dateOfBirth),
                ("Место рођења,\nопштина и држава:", d.fullPlaceOfBirth),
                (address, d.fullAddress),
                ("Датум промене адресе:", d.addressDate),
                ("Евиденцијски број\nстранца:", d.personalNumber),
                ("Пол:", d.sex),
                ("Основ боравка:", d.purposeOfStay),
                ("Напомена:", d.note),
            ]
        case .foreignerID:
            return [
                ("Презиме:", d.surname),
                ("Име:", d.givenName),
                ("Држављанство:", d.nationality),
                ("Датум рођења:", d.dateOfBirth),
                ("Основ боравка:", d.purposeOfStay),
                (address, d.fullAddress),
                ("Датум промене адресе:", d.addressDate),
                ("Евиденцијски број\nстранца:", d.personalNumber),
                ("Пол:", d.sex),
            ]
        case .citizenID:
            return [
                ("Презиме:", d.surname),
                ("Име:", d.givenName),
                ("Име једног родитеља:", d.parentName),
                ("Датум рођења:", d.dateOfBirth),
                ("Место рођења,\nопштина и држава:", d.fullPlaceOfBirth),
                (address, d.fullAddress),
                ("Датум промене адресе:", d.addressDate),
                ("ЈМБГ:", d.personalNumber),
                ("Пол:", d.sex),
            ]
        }
    }

    private func documentRows(_ d: CardDocument) -> [(String, String)] {
        let rows = [
            ("Документ издаје:", d.issuer),
            ("Број документа:", d.documentNumber),
            ("Датум издавања:", d.issuingDate),
            ("Важи до:", d.expiryDate),
        ]
        return d.kind == .residencePermit ? [("Назив документа:", d.documentName)] + rows : rows
    }

    private func notes(_ kind: CardDocument.Kind) -> [String] {
        let paragraphs: [String]
        switch kind {
        case .residencePermit:
            paragraphs = [
                "1. У чипу дозволе за привремени боравак и рад, подаци о имену и презимену имаоца дозволе исписани су онако како су исписани на самом обрасцу дозволе за привремени боравак латиничним писмом.",
                "2. Ако се име или презиме странца састоји од две или више речи чија дужина прелази 30 карактера за име, односно 36 карактера за презиме у чип се уписује пуно име странца, а на обрасцу дозволе за привремени боравак се уписује до 30 карактера за име, односно 36 карактера за презиме.",
            ]
        case .foreignerID:
            paragraphs = [
                "1. У чипу личне карте за странце, подаци о имену и презимену странца исписани су онако како су исписани на самом обрасцу личне карте за странца латиничним писмом.",
                "2. Ако се име или презиме странца састоји од две или више речи чија дужина прелази 30 карактера за име, односно 36 карактера за презиме, у чип се уписује пуно име и презиме странца, а на обрасцу личне карте за странца се уписује до 30 карактера за име, односно 36 карактера за презиме.",
            ]
        case .citizenID:
            paragraphs = [
                "1. У чипу личне карте, подаци о имену и презимену имаоца личне карте исписани су на националном писму онако како су исписани на самом обрасцу личне карте, док су остали подаци исписани латиничким писмом.",
                "2. Ако се име лица састоји од две речи чија је укупна дужина између 20 и 30 карактера или презимена од две речи чија је укупна дужина између 30 и 36 карактера, у чипу личне карте издате пре 18.08.2014. године, друга реч у имену или презимену скраћује се на прва два карактера",
            ]
        }
        return paragraphs.flatMap { wrap(label($0), width: PrintForm.right - PrintForm.left, size: 9) }
    }

    // MARK: - Drawing

    private mutating func row(_ name: String, _ value: String) {
        let top = y
        let nameLines = label(name).components(separatedBy: "\n")
        let valueLines = wrap(value, width: 330, size: size)
        for (i, line) in nameLines.enumerated() {
            y = top + Double(i) * 12
            text(line, x: textLeft)
        }
        for (i, line) in valueLines.enumerated() {
            y = top + Double(i) * 12
            text(line, x: textLeft + 128)
        }
        y = top + Double(max(nameLines.count, valueLines.count, 1) - 1) * 12 + rowStep
    }

    private func label(_ text: String) -> String {
        cyrillic ? text : latin(text)
    }

    /// Without a width, repeats the previous one.
    private mutating func rule(_ width: Double? = nil) {
        lineWeight = width ?? lineWeight
        commands.append(.line(y: y, width: lineWeight))
    }

    private mutating func text(_ string: String, x: Double) {
        guard !string.isEmpty else { return }
        commands.append(.text(string, x: x, y: y + size * ascent, size: size, spacing: spacing))
    }

    private func wrap(_ text: String, width: Double, size: Double) -> [String] {
        var lines: [String] = []
        var line = ""
        for word in text.split(whereSeparator: \.isWhitespace) {
            let candidate = line.isEmpty ? String(word) : line + " " + word
            if line.isEmpty || lineWidth(candidate, size) <= width {
                line = candidate
            } else {
                lines.append(line)
                line = String(word)
            }
            // A single word wider than the column is split by characters.
            while lineWidth(line, size) > width, line.count > 1 {
                var head = line
                while lineWidth(head, size) > width, head.count > 1 { head.removeLast() }
                lines.append(head)
                line = String(line.dropFirst(head.count))
            }
        }
        if !line.isEmpty { lines.append(line) }
        return lines
    }

    private func lineWidth(_ text: String, _ size: Double) -> Double {
        measure(text, size) + spacing * Double(text.count)
    }
}
