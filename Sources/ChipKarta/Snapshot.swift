import AppKit
import ChipKartaCore
import SwiftUI

/// Renders the main screens with sample data so that layout can be reviewed without a card.
@MainActor
enum Snapshot {
    static func write(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var document = CardDocument.sample
        document.photo = placeholderPhoto()

        for language in Language.allCases where language != .system {
            UserDefaults.standard.set(language.rawValue, forKey: Language.storageKey)
            png(DataView(document: document), size: NSSize(width: 760, height: 660),
                to: folder.appendingPathComponent("data-\(language.rawValue).png"))
        }
        UserDefaults.standard.removeObject(forKey: Language.storageKey)

        for cyrillic in [false, true] {
            let name = cyrillic ? "form-cyrillic.pdf" : "form-latin.pdf"
            let pdf = FormView(document: document, cyrillic: cyrillic).pdf
            try? pdf.write(to: folder.appendingPathComponent(name))
        }
    }

    private static func png(_ view: some View, size: NSSize, to url: URL) {
        let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: url)
    }

    /// A neutral silhouette instead of a real photo.
    private static func placeholderPhoto() -> Data? {
        let size = NSSize(width: 240, height: 320)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor(white: 0.88, alpha: 1).setFill()
            rect.fill()
            NSColor(white: 0.6, alpha: 1).setFill()
            NSBezierPath(ovalIn: NSRect(x: 75, y: 145, width: 90, height: 115)).fill()
            NSBezierPath(ovalIn: NSRect(x: 25, y: -110, width: 190, height: 240)).fill()
            return true
        }
        return image.tiffRepresentation
    }
}
