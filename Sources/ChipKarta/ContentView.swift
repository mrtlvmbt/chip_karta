import ChipKartaCore
import SwiftUI

struct ContentView: View {
    enum Mode: String {
        case data
        case form
    }

    @ObservedObject var monitor: CardMonitor
    @AppStorage("viewMode") private var mode = Mode.data
    @AppStorage("cyrillicForm") private var cyrillicForm = false
    // Read here so that the view is rebuilt when the language changes.
    @AppStorage(Language.storageKey) private var language = Language.system

    var body: some View {
        content
            .id(language)
            .frame(minWidth: 660, minHeight: 560)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker(tr("view.mode"), selection: $mode) {
                        Text(tr("view.data")).tag(Mode.data)
                        Text(tr("view.form")).tag(Mode.form)
                    }
                    .pickerStyle(.segmented)
                    .disabled(monitor.document == nil)
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { monitor.document.map(Export.savePDF) } label: {
                        Label(tr("action.savePDF"), systemImage: "square.and.arrow.down")
                    }
                    .help(tr("action.savePDF"))
                    .disabled(monitor.document == nil)
                    Button { monitor.document.map(Export.printForm) } label: {
                        Label(tr("action.print"), systemImage: "printer")
                    }
                    .help(tr("action.print"))
                    .disabled(monitor.document == nil)
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch monitor.state {
        case .noReader:
            StatusView(icon: "cable.connector", title: tr("status.noReader"))
        case .noCard:
            StatusView(icon: "creditcard", title: tr("status.noCard"), hint: tr("status.noCard.hint"))
        case .reading:
            VStack(spacing: 16) {
                ProgressView()
                Text(tr("status.reading"))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .unsupported:
            StatusView(icon: "exclamationmark.triangle", title: tr("error.unsupported"), retry: monitor.readAgain)
        case let .failed(detail):
            StatusView(icon: "exclamationmark.triangle", title: tr("error.read", detail), retry: monitor.readAgain)
        case let .ready(document):
            VStack(spacing: 0) {
                WarningsView(warnings: document.warnings)
                if mode == .form {
                    ScrollView([.vertical, .horizontal]) {
                        FormPreview(document: document, cyrillic: cyrillicForm)
                            .frame(width: PrintForm.pageWidth, height: PrintForm.pageHeight)
                            .shadow(radius: 4)
                            .padding(24)
                    }
                    .background(Color(nsColor: .underPageBackgroundColor))
                } else {
                    DataView(document: document)
                }
            }
        }
    }
}

struct StatusView: View {
    let icon: String
    let title: String
    var hint: String?
    var retry: (() -> Void)?

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title).font(.title2)
            if let hint { Text(hint).foregroundStyle(.secondary) }
            if let retry { Button(tr("action.retry"), action: retry) }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct WarningsView: View {
    let warnings: [ReadWarning]

    var body: some View {
        if !warnings.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(warnings.enumerated()), id: \.offset) { item in
                    Label(text(item.element), systemImage: "exclamationmark.triangle")
                }
            }
            .textSelection(.enabled)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.18))
        }
    }

    private func text(_ warning: ReadWarning) -> String {
        switch warning {
        case let .incompleteData(detail): return tr("warning.incomplete", detail)
        case let .photoUnreadable(detail): return tr("warning.photoUnreadable", detail)
        case let .photoUnknownFormat(detail): return tr("warning.photoFormat", detail)
        }
    }
}

struct DataView: View {
    let document: CardDocument

    var body: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 28) {
                photo
                VStack(alignment: .leading, spacing: 24) {
                    section("section.person", [
                        ("field.surname", document.surname),
                        ("field.givenName", document.givenName),
                        ("field.parentName", document.parentName),
                        ("field.nationality", document.nationality),
                        ("field.dateOfBirth", document.dateOfBirth),
                        ("field.placeOfBirth", document.fullPlaceOfBirth),
                        ("field.address", document.fullAddress),
                        ("field.addressDate", document.addressDate),
                        ("field.personalNumber", document.personalNumber),
                        ("field.sex", document.sex),
                        ("field.purpose", document.purposeOfStay),
                        ("field.note", document.note),
                    ])
                    section("section.document", [
                        ("field.documentName", document.documentName),
                        ("field.issuer", document.issuer),
                        ("field.documentNumber", document.documentNumber),
                        ("field.issuingDate", document.issuingDate),
                        ("field.expiryDate", document.expiryDate),
                    ])
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(24)
        }
    }

    private var photo: some View {
        Group {
            if let image = document.photo.flatMap({ NSImage(data: $0) }) {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                Text(tr("photo.missing"))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.secondary.opacity(0.1))
            }
        }
        .frame(width: 150, height: 200)
    }

    private func section(_ title: String, _ rows: [(key: String, value: String)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr(title)).font(.headline)
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 7) {
                ForEach(rows.filter { !$0.value.isEmpty }, id: \.key) { row in
                    GridRow {
                        Text(tr(row.key))
                            .foregroundStyle(.secondary)
                            .frame(width: 170, alignment: .leading)
                        Text(row.value)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }
}
