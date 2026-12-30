import AppKit
import ChipKartaCore
import SwiftUI

/// Draws the A4 form. The same view is used for the preview, printing and PDF export.
final class FormView: NSView {
    var form: PrintForm { didSet { needsDisplay = true } }
    var photo: NSImage? { didSet { needsDisplay = true } }

    static let pageRect = NSRect(x: 0, y: 0, width: PrintForm.pageWidth, height: PrintForm.pageHeight)

    init(document: CardDocument, cyrillic: Bool) {
        form = Self.makeForm(document, cyrillic: cyrillic)
        photo = document.photo.flatMap { NSImage(data: $0) }
        super.init(frame: Self.pageRect)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    static func makeForm(_ document: CardDocument, cyrillic: Bool) -> PrintForm {
        PrintForm(document, cyrillic: cyrillic, printDate: Date()) { text, size in
            Double((text as NSString).size(withAttributes: [.font: font(size)]).width)
        }
    }

    private static func font(_ size: Double) -> NSFont {
        NSFont(name: "ArialMT", size: size) ?? NSFont(name: "Helvetica", size: size) ?? .systemFont(ofSize: size)
    }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.setFill()
        bounds.fill()
        NSColor.black.setStroke()
        for command in form.commands {
            switch command {
            case let .line(y, width):
                let path = NSBezierPath()
                path.lineWidth = width
                path.move(to: NSPoint(x: PrintForm.left, y: y))
                path.line(to: NSPoint(x: PrintForm.right, y: y))
                path.stroke()
            case let .photo(x, y, width, height):
                let rect = NSRect(x: x, y: y, width: width, height: height)
                photo?.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1,
                            respectFlipped: true, hints: nil)
                let border = NSBezierPath(rect: rect)
                border.lineWidth = 0.48
                border.stroke()
            case let .text(string, x, y, size, spacing):
                let font = Self.font(size)
                // In a flipped view the drawing point is the top of the line box.
                (string as NSString).draw(
                    at: NSPoint(x: x, y: y - Double(font.ascender)),
                    withAttributes: [.font: font, .kern: spacing, .foregroundColor: NSColor.black]
                )
            }
        }
    }

    var pdf: Data { dataWithPDF(inside: bounds) }

    func runPrintPanel() {
        let info = (NSPrintInfo.shared.copy() as? NSPrintInfo) ?? NSPrintInfo()
        info.paperSize = NSSize(width: 595.28, height: 841.89)
        info.topMargin = 0
        info.bottomMargin = 0
        info.leftMargin = 0
        info.rightMargin = 0
        info.horizontalPagination = .fit
        info.verticalPagination = .fit
        info.isHorizontallyCentered = true
        info.isVerticallyCentered = true
        NSPrintOperation(view: self, printInfo: info).run()
    }
}

struct FormPreview: NSViewRepresentable {
    let document: CardDocument
    let cyrillic: Bool

    func makeNSView(context: Context) -> FormView {
        FormView(document: document, cyrillic: cyrillic)
    }

    func updateNSView(_ view: FormView, context: Context) {
        view.form = FormView.makeForm(document, cyrillic: cyrillic)
        view.photo = document.photo.flatMap { NSImage(data: $0) }
    }
}
