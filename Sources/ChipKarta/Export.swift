import AppKit
import ChipKartaCore
import UniformTypeIdentifiers

@MainActor
enum Export {
    private static func formView(_ document: CardDocument) -> FormView {
        FormView(document: document, cyrillic: UserDefaults.standard.bool(forKey: "cyrillicForm"))
    }

    static func printForm(_ document: CardDocument) {
        formView(document).runPrintPanel()
    }

    static func savePDF(_ document: CardDocument) {
        save(formView(document).pdf, name: baseName(document), type: .pdf)
    }

    static func savePhoto(_ document: CardDocument) {
        guard let photo = document.photo else { return }
        let type = UTType(filenameExtension: document.photoExtension) ?? .data
        save(photo, name: baseName(document) + " photo", type: type)
    }

    private static func baseName(_ document: CardDocument) -> String {
        let name = [document.givenName, document.surname].filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? "card" : name.replacingOccurrences(of: "/", with: "-")
    }

    private static func save(_ data: Data, name: String, type: UTType) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        panel.allowedContentTypes = [type]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = tr("error.save", error.localizedDescription)
            alert.runModal()
        }
    }
}
