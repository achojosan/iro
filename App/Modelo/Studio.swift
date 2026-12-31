import Observation
import SwiftUI
import UniformTypeIdentifiers

/// Estado de la ventana: qué carpetas hay elegidas y qué icono se está preparando.
@Observable
final class Studio {
    enum Section: String, CaseIterable, Identifiable {
        case presets = "Listos"
        case symbols = "Símbolos"
        case emoji = "Emoji"
        case image = "Imagen"
        var id: Self { self }
        var isSearchable: Bool { self != .image }
    }

    enum Outcome: Equatable { case applied, restored }

    private(set) var folders: [URL] = []
    var style = PresetLibrary.groups[0].presets[0].style {
        didSet { if style != oldValue { outcome = nil } }
    }
    var section = Section.presets
    var query = ""
    /// Se está arrastrando por el mezclador: el color cambia muchas veces por segundo y no se anima.
    var isMixing = false
    /// Último color propio. Se recuerda entre sesiones.
    private(set) var customTint = (UserDefaults.standard.object(forKey: "colorPropio") as? Int).map { Tint(hex: $0) }
    /// Se está poniendo nombre al icono para guardarlo en «Tuyos».
    var isSaving = false
    private(set) var outcome: Outcome?
    var errorMessage: String?

    // Cada cambio dispara una animación de la carpeta grande.
    private(set) var arrivals = 0
    private(set) var stamps = 0

    /// Logotipos y colores encontrados en la carpeta elegida.
    private(set) var project = ProjectIdentity()
    private(set) var isScanning = false
    private var scan: Task<Void, Never>?

    private(set) var saved: [Preset] = []
    private let storage: URL

    init(storage: URL = .applicationSupportDirectory.appending(path: "Iro/presets.json")) {
        self.storage = storage
        guard let data = try? Data(contentsOf: storage) else { return }
        if let presets = try? JSONDecoder().decode([Preset].self, from: data) {
            saved = presets
        } else {
            // Un archivo ilegible no se pisa: se aparta por si se puede recuperar.
            let backup = storage.deletingPathExtension().appendingPathExtension("ilegible.json")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.moveItem(at: storage, to: backup)
        }
    }

    // MARK: - Carpetas

    var folderTitle: String {
        switch folders.count {
        case 0: "Suelta una carpeta"
        case 1: FileManager.default.displayName(atPath: folders[0].path)
        default: "\(folders.count) carpetas"
        }
    }

    var folderDetail: String {
        switch folders.count {
        case 0: "o varias a la vez"
        case 1: (folders[0].deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
        default: folders.map { FileManager.default.displayName(atPath: $0.path) }.formatted(.list(type: .and))
        }
    }

    func chooseFolders() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = "Elegir"
        panel.message = "Elige una o varias carpetas"
        if panel.runModal() == .OK { receive(panel.urls) }
    }

    /// Reparte lo que llega arrastrando: las carpetas se eligen y una imagen pasa a ser el motivo.
    @discardableResult
    func receive(_ urls: [URL]) -> Bool {
        let dropped = urls.filter(FolderIconService.isFolder)
        if !dropped.isEmpty {
            var seen = Set<URL>()
            folders = dropped.map(\.standardizedFileURL).filter { seen.insert($0).inserted }
            outcome = nil
            arrivals += 1
            readProject()
            return true
        }
        if let url = urls.first, useImage(at: url) { return true }
        errorMessage = "Solo se pueden usar carpetas, o una imagen para ponerla en ellas."
        return false
    }

    /// Con varias carpetas no hay un logotipo que valga para todas.
    private func readProject() {
        scan?.cancel()
        project = ProjectIdentity()
        isScanning = false
        guard folders.count == 1 else { return }
        let folder = folders[0]
        isScanning = true
        scan = Task {
            let identity = await ProjectScanner.scan(folder)
            guard !Task.isCancelled else { return }
            withAnimation(Motion.smooth) {
                project = identity
                isScanning = false
            }
        }
    }

    // MARK: - Icono

    func apply(undo: UndoManager?) {
        change(to: FolderIconRenderer.icon(for: style), outcome: .applied, undo: undo, name: "Aplicar icono")
    }

    func restore(undo: UndoManager?) {
        change(to: nil, outcome: .restored, undo: undo, name: "Restaurar icono")
    }

    private func change(to icon: NSImage?, outcome: Outcome, undo: UndoManager?, name: String) {
        guard !folders.isEmpty else { return }
        let previous = folders.map { ($0, FolderIconService.currentIcon(of: $0)) }
        set(folders.map { ($0, icon) }, previous: previous, outcome: outcome, undo: undo, name: name)
    }

    private func set(_ changes: [(URL, NSImage?)], previous: [(URL, NSImage?)], outcome: Outcome?,
                     undo: UndoManager?, name: String) {
        let failed = Set(changes.filter { !FolderIconService.set($0.1, on: $0.0) }.map(\.0))
        let done = changes.filter { !failed.contains($0.0) }

        if !done.isEmpty {
            let revert = previous.filter { !failed.contains($0.0) }
            undo?.registerUndo(withTarget: self) { [weak undo] studio in
                studio.set(revert, previous: done, outcome: nil, undo: undo, name: name)
            }
            undo?.setActionName(name)
            stamps += 1
        }
        self.outcome = failed.isEmpty ? outcome : nil
        if !failed.isEmpty {
            let names = failed.map(\.lastPathComponent).sorted().formatted(.list(type: .and))
            errorMessage = "No se ha podido cambiar el icono de \(names). Comprueba que la carpeta sigue ahí y que tienes permiso para modificarla."
        }
    }

    func useCustom(_ tint: Tint) {
        customTint = tint
        style.tint = tint
        UserDefaults.standard.set(tint.hex, forKey: "colorPropio")
    }

    // MARK: - Imagen

    func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.prompt = "Elegir"
        if panel.runModal() == .OK, let url = panel.url, !useImage(at: url) {
            errorMessage = "No se ha podido leer esa imagen."
        }
    }

    private func useImage(at url: URL) -> Bool {
        guard let image = ImportedImage(contentsOf: url) else { return false }
        style.glyph = .image(image.glyph)
        section = .image
        return true
    }

    // MARK: - Presets propios

    func save(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        saved.append(Preset(id: UUID().uuidString, name: trimmed.isEmpty ? "Sin nombre" : trimmed, style: style))
        store()
    }

    func delete(_ preset: Preset) {
        saved.removeAll { $0.id == preset.id }
        store()
    }

    func move(_ ids: [Preset.ID], before target: Preset.ID?) {
        let moving = saved.filter { ids.contains($0.id) }
        guard !moving.isEmpty, target.map(ids.contains) != true else { return }
        saved.removeAll { ids.contains($0.id) }
        let index = target.flatMap { id in saved.firstIndex { $0.id == id } } ?? saved.endIndex
        saved.insert(contentsOf: moving, at: index)
        store()
    }

    private func store() {
        do {
            try FileManager.default.createDirectory(at: storage.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(saved).write(to: storage, options: .atomic)
        } catch {
            errorMessage = "No se han podido guardar tus presets: \(error.localizedDescription)"
        }
    }
}
