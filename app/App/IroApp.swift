import SwiftUI

@main
struct IroApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Window("Iro", id: "principal") {
            ContentView()
                .environment(delegate.studio)
        }
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(width: 1060, height: 700)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Elegir carpeta…", systemImage: "folder") { delegate.studio.chooseFolders() }
                    .keyboardShortcut("o")
                Button("Guardar en Tuyos…", systemImage: "bookmark") { delegate.studio.isSaving = true }
                    .keyboardShortcut("s")
                Divider()
                Button("Aplicar icono", systemImage: "checkmark") { delegate.studio.apply(undo: undoManager) }
                    .keyboardShortcut(.return)
                    .disabled(delegate.studio.folders.isEmpty)
                Button("Restaurar icono", systemImage: "arrow.uturn.backward") { delegate.studio.restore(undo: undoManager) }
                    .keyboardShortcut(.delete)
                    .disabled(delegate.studio.folders.isEmpty)
            }
        }
    }

    private var undoManager: UndoManager? { NSApp.mainWindow?.undoManager }
}

/// Recibe las carpetas que se sueltan en el icono del Dock o llegan con «Abrir con».
final class AppDelegate: NSObject, NSApplicationDelegate {
    let studio = Studio()

    func application(_ application: NSApplication, open urls: [URL]) {
        studio.receive(urls)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
