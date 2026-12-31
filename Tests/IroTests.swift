import AppKit
import Testing
@testable import Iro

struct IroTests {
    /// Carpeta temporal propia de cada prueba.
    private func temporaryFolder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "iro-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func iconFile(_ folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.path + "/Icon\r")
    }

    @Test func todosLosSimbolosExisten() {
        var names = SymbolLibrary.groups.flatMap(\.items).map(\.symbol)
        for preset in PresetLibrary.groups.flatMap(\.presets) {
            if case .symbol(let name) = preset.style.glyph { names.append(name) }
        }
        let missing = names.filter { NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil }
        #expect(missing.isEmpty, "\(missing)")
    }

    @Test func noHayIdentificadoresRepetidos() {
        let presets = PresetLibrary.groups.flatMap(\.presets).map(\.id)
        #expect(Set(presets).count == presets.count)
        let symbols = SymbolLibrary.groups.flatMap(\.items).map(\.symbol)
        #expect(Set(symbols).count == symbols.count)
        #expect(Set(EmojiLibrary.items.map(\.emoji)).count == EmojiLibrary.items.count)
    }

    @Test func aplicaYRestaura() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let icon = FolderIconRenderer.icon(for: IconStyle(tint: .salvia, glyph: .symbol("star")))
        #expect(FolderIconService.set(icon, on: folder))
        #expect(FolderIconService.hasCustomIcon(folder) && iconFile(folder))
        #expect(FolderIconService.set(nil, on: folder))
        #expect(!FolderIconService.hasCustomIcon(folder) && !iconFile(folder))
    }

    /// El símbolo de «Personalizar carpeta» tapa el icono: hay que apartarlo y devolverlo intacto.
    @Test func respetaLaPersonalizacionDelFinder() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let key = "com.apple.icon.folder#S", value = Data(#"{"sym":"star.fill"}"#.utf8)
        func native() -> Data? {
            var bytes = [UInt8](repeating: 0, count: 64)
            let size = getxattr(folder.path, key, &bytes, 64, 0, 0)
            return size > 0 ? Data(bytes[..<size]) : nil
        }
        _ = value.withUnsafeBytes { setxattr(folder.path, key, $0.baseAddress, value.count, 0, 0) }

        let icon = FolderIconRenderer.icon(for: IconStyle(tint: .salvia))
        #expect(FolderIconService.set(icon, on: folder) && native() == nil)
        #expect(FolderIconService.set(icon, on: folder), "aplicar dos veces no pierde la copia")
        #expect(FolderIconService.set(nil, on: folder) && native() == value)
    }

    @Test func leeElIconoDeAndroid() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let android = "xmlns:android=\"http://schemas.android.com/apk/res/android\""
        let files = [
            "mipmap-anydpi-v26/ic_launcher.xml": "<adaptive-icon \(android)><background android:drawable=\"@color/fondo\"/><foreground android:drawable=\"@drawable/figura\"/></adaptive-icon>",
            "drawable/figura.xml": "<vector \(android) android:viewportWidth=\"108\" android:viewportHeight=\"108\"><group android:scaleX=\"0.5\" android:scaleY=\"0.5\"><path android:fillColor=\"#FFFFFFFF\" android:pathData=\"M20,20L180,60L60,180Z\"/></group></vector>",
            "values/colors.xml": "<resources><color name=\"fondo\">#FF1F2A6B</color></resources>",
        ]
        for (path, text) in files {
            let url = folder.appending(path: "res/\(path)")
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
        let preset = try #require(await ProjectScanner.scan(folder).presets.first)
        #expect(preset.name == "Icono de Android" && preset.style.tint == Tint(hex: 0x1F2A6B))
    }

    @Test func buscaPorNombreEnCadaSeccion() {
        #expect(SymbolLibrary.matching("casa").map(\.symbol) == ["house"])
        #expect(SymbolLibrary.matching("tortoise").map(\.symbol) == ["tortoise"], "vale el nombre exacto de cualquier SF Symbol")
        #expect(EmojiLibrary.matching("musica").map(\.emoji) == ["🎵", "🎧"], "sin tildes también")
        #expect(EmojiLibrary.matching("qwxk").isEmpty && SymbolLibrary.matching("qwxk").isEmpty)
    }

    @Test func deshacerDevuelveElIconoAnterior() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let studio = Studio(storage: folder.appending(path: "p.json"))
        let undo = UndoManager()
        undo.groupsByEvent = false
        func grouped(_ body: () -> Void) { undo.beginUndoGrouping(); body(); undo.endUndoGrouping() }

        studio.receive([folder])
        studio.style = IconStyle(tint: .arcilla)
        grouped { studio.apply(undo: undo) }
        #expect(studio.outcome == .applied)
        let first = try #require(center(of: folder))

        studio.style = IconStyle(tint: .grafito)
        grouped { studio.apply(undo: undo) }
        let second = try #require(center(of: folder))
        #expect(distance(first, second) > 0.2)

        undo.undo()
        #expect(distance(try #require(center(of: folder)), first) < 0.03)
        undo.undo()
        #expect(!FolderIconService.hasCustomIcon(folder))
        undo.redo()
        #expect(FolderIconService.hasCustomIcon(folder))
    }

    @Test func avisaSiLaCarpetaYaNoEsta() throws {
        let folder = try temporaryFolder()
        let studio = Studio(storage: folder.appending(path: "p.json"))
        studio.receive([folder])
        try FileManager.default.removeItem(at: folder)
        studio.apply(undo: nil)
        #expect(studio.errorMessage != nil && studio.outcome == nil)
    }

    @Test func avisaSiNoHayPermiso() throws {
        let folder = try temporaryFolder()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
            try? FileManager.default.removeItem(at: folder)
        }
        let studio = Studio(storage: .temporaryDirectory.appending(path: UUID().uuidString))
        studio.receive([folder])
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        studio.apply(undo: nil)
        #expect(studio.errorMessage != nil && studio.outcome == nil)
    }

    @Test func rechazaArchivosYAplicaciones() throws {
        let studio = Studio(storage: .temporaryDirectory.appending(path: UUID().uuidString))
        studio.receive([URL(filePath: "/System/Applications/Calculator.app"), URL(filePath: "/etc/hosts")])
        #expect(studio.folders.isEmpty)
    }

    @Test func guardaOrdenaYRecuperaLosPresetsPropios() throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "p.json")
        let studio = Studio(storage: file)
        for name in ["A", "B", "C"] { studio.save(named: name) }
        studio.move([studio.saved[2].id], before: studio.saved[0].id)
        #expect(studio.saved.map(\.name) == ["C", "A", "B"])
        studio.move([studio.saved[0].id], before: nil)
        studio.delete(studio.saved[0])
        #expect(Studio(storage: file).saved.map(\.name) == ["B", "C"])
    }

    // MARK: - Lectura de proyectos

    @Test(arguments: [
        ("--color-primary: #0F5FA8;", 0x0F5FA8), ("primary: '#abc',", 0xAABBCC), ("--brand: rgb(12, 34, 56);", 0x0C2238),
        ("--accent: hsl(0 100% 50%);", 0xFF0000), ("--primary: 240 100% 50%;", 0x0000FF), ("--primary: oklch(0.628 0.2577 29.23);", 0xFF0000),
        (##"<color name="colorPrimary">#FF2E7D32</color>"##, 0x2E7D32), ("val Primary = Color(0xFF2E7D32)", 0x2E7D32),
        (##"<meta name="theme-color" content="#123456">"##, 0x123456),
    ])
    func leeColores(_ text: String, _ expected: Int) throws {
        let match = try #require(ColorParser.namedColors(in: text).first)
        #expect(RGB.distance(match.color, RGB.color(expected)) < 0.03, "\(String(RGB.hex(match.color), radix: 16))")
    }

    @Test func reconoceUnProyecto() async throws {
        let folder = try temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        for path in ["public", "node_modules/x"] {
            try FileManager.default.createDirectory(at: folder.appending(path: path), withIntermediateDirectories: true)
        }
        let logo = ##"<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100"><path d="M50 5 95 95H5z" fill="#111"/></svg>"##
        try logo.write(to: folder.appending(path: "public/logo.svg"), atomically: true, encoding: .utf8)
        try logo.replacing("M50 5 95 95H5z", with: "M0 0h9v90h70v9H0z").write(to: folder.appending(path: "node_modules/x/logo.svg"), atomically: true, encoding: .utf8)
        try ":root { --brand: #C2410C; --brand-foreground: #00FF00 }".write(to: folder.appending(path: "public/app.css"), atomically: true, encoding: .utf8)

        let identity = await ProjectScanner.scan(folder)
        #expect(identity.presets.map(\.name) == ["Logo"])
        #expect(identity.tints.first == Tint(hex: 0xC2410C))
        let style = try #require(identity.presets.first?.style)
        guard case .image(let glyph) = style.glyph else { Issue.record("sin imagen"); return }
        #expect(glyph.engraved && style.tint == Tint(hex: 0xC2410C))
    }

    @Test func noRastreaLaCarpetaDeUsuario() async {
        #expect(await ProjectScanner.scan(.homeDirectory).isEmpty)
    }

    // MARK: - Color en el centro del frontal

    private func center(of folder: URL) -> SIMD3<Double>? {
        // Se lee del propio archivo: `icon(forFile:)` puede venir de una caché.
        guard let data = resourceFork(folder), let range = data.range(of: Data("icns".utf8)),
              let image = NSImage(data: data[range.lowerBound...]) else { return nil }
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 256, pixelsHigh: 256, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: NSRect(x: 0, y: 0, width: 256, height: 256))
        NSGraphicsContext.restoreGraphicsState()
        guard let c = bitmap.colorAt(x: 128, y: 145) else { return nil }
        return SIMD3(c.redComponent, c.greenComponent, c.blueComponent)
    }

    private func resourceFork(_ folder: URL) -> Data? {
        try? Data(contentsOf: URL(filePath: folder.path + "/Icon\r/..namedfork/rsrc"))
    }

    private func distance(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
        let d = a - b
        return (d * d).sum().squareRoot()
    }
}
