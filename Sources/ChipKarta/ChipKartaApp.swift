import ChipKartaCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // `--snapshot <folder>` renders the screens with sample data and quits; used by CI.
        let arguments = CommandLine.arguments
        if let i = arguments.firstIndex(of: "--snapshot"), i + 1 < arguments.count {
            Snapshot.write(to: URL(fileURLWithPath: arguments[i + 1]))
            exit(0)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct ChipKartaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var monitor = CardMonitor()
    @AppStorage(Language.storageKey) private var language = Language.system
    @AppStorage("cyrillicForm") private var cyrillicForm = false

    var body: some Scene {
        Window("ChipKarta", id: "main") {
            ContentView(monitor: monitor)
                .onAppear {
                    if CommandLine.arguments.contains("--demo") {
                        monitor.show(.sample)
                    } else {
                        monitor.start()
                    }
                }
        }
        .defaultSize(width: 760, height: 720)
        .commands {
            CommandGroup(replacing: .printItem) {
                Button(tr("action.savePDF")) { monitor.document.map(Export.savePDF) }
                    .keyboardShortcut("s")
                    .disabled(monitor.document == nil)
                Button(tr("action.savePhoto")) { monitor.document.map(Export.savePhoto) }
                    .disabled(monitor.document?.photo == nil)
                Button(tr("action.print")) { monitor.document.map(Export.printForm) }
                    .keyboardShortcut("p")
                    .disabled(monitor.document == nil)
            }
            CommandMenu(tr("menu.card")) {
                Button(tr("action.retry")) { monitor.readAgain() }
                    .keyboardShortcut("r")
                Button(tr("action.clear")) { monitor.clear() }
                    .disabled(monitor.document == nil)
                Divider()
                Toggle(tr("menu.cyrillicForm"), isOn: $cyrillicForm)
                Picker(tr("menu.language"), selection: $language) {
                    ForEach(Language.allCases) { Text($0.title).tag($0) }
                }
            }
        }
    }
}
