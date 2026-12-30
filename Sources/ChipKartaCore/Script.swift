/// Serbian Cyrillic to Latin.
public func latin(_ text: String) -> String {
    text.map { table[$0] ?? String($0) }.joined()
}

private let table: [Character: String] = {
    let cyrillic = Array("абвгдђежзијклљмнњопрстћуфхцчџш")
    let latin = ["a", "b", "v", "g", "d", "đ", "e", "ž", "z", "i", "j", "k", "l", "lj", "m", "n", "nj",
                 "o", "p", "r", "s", "t", "ć", "u", "f", "h", "c", "č", "dž", "š"]
    var result: [Character: String] = [:]
    for (c, l) in zip(cyrillic, latin) {
        result[c] = l
        // Digraphs in all-caps words ("LJ") do not occur in the form labels.
        result[Character(c.uppercased())] = l.prefix(1).uppercased() + l.dropFirst()
    }
    return result
}()
