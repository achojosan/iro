import AppKit

/// Lo que se ha reconocido de un proyecto: iconos ya preparados y sus colores.
nonisolated struct ProjectIdentity: Sendable {
    var presets: [Preset] = []
    var tints: [Tint] = []
    var isEmpty: Bool { presets.isEmpty && tints.isEmpty }
}

/// Busca el logotipo y los colores de un proyecto. Solo lee, y nada sale del Mac.
nonisolated enum ProjectScanner {
    private struct Candidate { let url: URL; let name: String; let score: Int }

    private static let skipped: Set<String> = [
        "node_modules", "Pods", "Carthage", "DerivedData", "build", "vendor", "target", "venv", "__pycache__",
        "coverage", "Library", "xcuserdata",
    ]
    private static let images: Set<String> = ["svg", "png", "webp", "ico", "icns", "jpg", "jpeg", "pdf"]
    private static let code: Set<String> = ["css", "scss", "sass", "less", "html", "xml", "json", "webmanifest", "js", "ts", "mjs", "jsx", "tsx", "kt", "swift", "dart"]
    /// Fuera de las hojas de estilo solo se miran los archivos que suelen declarar colores.
    private static let codeNames = ["color", "theme", "token", "style", "tailwind", "manifest", "index", "app.json", "palette", "brand", "marca"]

    @concurrent static func scan(_ folder: URL) async -> ProjectIdentity {
        guard isReasonable(folder) else { return ProjectIdentity() }

        var candidates: [Candidate] = []
        var colors: [(color: SIMD3<Float>, weight: Int)] = []
        var visited = 0, readFiles = 0
        let root = folder.standardizedFileURL.pathComponents.count
        let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey]
        let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])

        while let url = enumerator?.nextObject() as? URL {
            visited += 1
            if visited > 20_000 || Task.isCancelled { break }
            let name = url.lastPathComponent
            let depth = url.standardizedFileURL.pathComponents.count - root
            let values = try? url.resourceValues(forKeys: Set(keys))

            if values?.isDirectory == true {
                if skipped.contains(name) || depth > 8 { enumerator?.skipDescendants(); continue }
                switch url.pathExtension {
                case "app", "framework", "xcodeproj", "xcworkspace", "bundle":
                    enumerator?.skipDescendants()
                case "icon":
                    candidates.append(Candidate(url: url, name: "Icono", score: 108 - penalty(url, depth, folder)))
                    enumerator?.skipDescendants()
                case "appiconset", "iconset":
                    if let largest = largestImage(in: url) {
                        candidates.append(Candidate(url: largest, name: "Icono", score: 104 - penalty(url, depth, folder)))
                    }
                    enumerator?.skipDescendants()
                case "colorset":
                    if let data = try? Data(contentsOf: url.appending(path: "Contents.json")), let color = ColorParser.catalogColor(data) {
                        let isMain = ["accent", "brand", "primary", "marca"].contains { name.lowercased().contains($0) }
                        colors.append((color, isMain ? 14 : 2))
                    }
                    enumerator?.skipDescendants()
                default: break
                }
                continue
            }

            if name == "ic_launcher.xml", url.deletingLastPathComponent().lastPathComponent.hasPrefix("mipmap-anydpi") {
                // Es el icono que se ve en el móvil: va por delante de sus copias en mapa de bits.
                candidates.append(Candidate(url: url, name: "Icono de Android", score: 116 - penalty(url, depth, folder)))
                continue
            }

            let size = values?.fileSize ?? 0
            let type = url.pathExtension.lowercased()
            if images.contains(type), size > 0, size < 12_000_000,
               let (label, score) = classify(url, project: folder.lastPathComponent) {
                let vector = type == "svg" || type == "pdf" ? 6 : type == "ico" ? -6 : 0
                candidates.append(Candidate(url: url, name: label, score: score + vector - penalty(url, depth, folder)))
            } else if code.contains(type), size > 0, size < 300_000, readFiles < 400,
                      ["css", "scss", "sass", "less"].contains(type) || codeNames.contains(where: name.lowercased().contains),
                      let text = try? String(contentsOf: url, encoding: .utf8) {
                readFiles += 1
                // Un color que aparece en muchos sitios pesa más, pero cada archivo cuenta con medida.
                var perFile: [Int: Int] = [:]
                for match in ColorParser.namedColors(in: text) {
                    perFile[RGB.hex(match.color)] = max(perFile[RGB.hex(match.color)] ?? 0, match.weight)
                }
                colors += perFile.map { (RGB.color($0.key), $0.value) }
            }
        }

        var logos: [(candidate: Candidate, image: ImportedImage)] = []
        for candidate in candidates.sorted(by: { ($0.score, $1.url.path) > ($1.score, $0.url.path) }).prefix(24) {
            if logos.count == 6 || Task.isCancelled { break }
            var image: ImportedImage?
            if ["icon", "xml"].contains(candidate.url.pathExtension) {
                if let file = candidate.url.pathExtension == "icon" ? IconComposerFile.read(candidate.url) : AndroidIcon.read(candidate.url) {
                    image = ImportedImage(file.image)
                    // El fondo del icono es el color con el que se reconoce la aplicación.
                    if let background = file.background { colors.append((background, 20)) }
                }
            } else {
                image = ImportedImage(contentsOf: candidate.url)
            }
            // Un recuadro liso no es un logotipo (suele ser un SVG que depende de estilos externos).
            guard let image, image.glyph.hasTransparency || image.colors.count > 1,
                  !logos.contains(where: { $0.image.looksLike(image) }) else { continue }
            logos.append((candidate, image))
        }
        for logo in logos.prefix(2) {
            colors += logo.image.colors.prefix(3).map { ($0, RGB.saturation($0) > 0.15 ? 5 : 1) }
        }

        let tints = rank(colors)
        return ProjectIdentity(presets: presets(logos.map { ($0.candidate.name, $0.candidate.url, $0.image) }, tints: tints), tints: tints)
    }

    // MARK: - Reconocer

    /// La carpeta de usuario o un disco entero no son un proyecto.
    private static func isReasonable(_ folder: URL) -> Bool {
        let path = folder.standardizedFileURL.path
        let home = URL.homeDirectory.path
        return !home.hasPrefix(path) && !path.hasPrefix(home + "/Library") && !path.hasPrefix("/System") && folder.pathComponents.count > 2
    }

    private static func classify(_ url: URL, project: String) -> (String, Int)? {
        let base = url.deletingPathExtension().lastPathComponent.lowercased()
        let words = Set(base.split { !$0.isLetter }.map(String.init))
        if base.contains("apple-touch-icon") { return ("Icono", 86) }
        if base.hasPrefix("ic_launcher") {
            return base.contains("background") || base.contains("monochrome") ? nil : ("Icono de Android", base.contains("foreground") ? 80 : 98)
        }
        if base.contains("favicon") { return ("Favicon", 88) }
        if !words.isDisjoint(with: ["logo", "logotipo", "isotipo", "logomark", "imagotipo", "simbolo", "symbol"]) || base.hasSuffix("logo") { return ("Logo", 90) }
        if !words.isDisjoint(with: ["wordmark", "logotype"]) { return ("Nombre", 58) }
        if base.wholeMatch(of: /(app[-_ ]?)?icon([-_@ ]?\d+(x\d+)?)?(@\dx)?/) != nil || base == "appicon" { return ("Icono", 84) }
        if url.pathExtension == "icns" { return ("Icono", 94) }
        if base == project.lowercased() { return ("Logo", 72) }
        return nil
    }

    private static func penalty(_ url: URL, _ depth: Int, _ folder: URL) -> Int {
        let path = url.path.dropFirst(folder.path.count).lowercased()
        let noisy = ["test", "example", "ejemplo", "demo", "screenshot", "captura", "fixture", "old", "anterior", "reference", "/dist/", "/docs/", "propuesta", "proposal", "idea", "concept", "draft", "boceto", "output"]
        return depth * 2 + (noisy.contains(where: path.contains) ? 25 : 0)
    }

    private static func largestImage(in folder: URL) -> URL? {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return files.filter { images.contains($0.pathExtension.lowercased()) }.max {
            ((try? $0.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) < ((try? $1.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        }
    }

    // MARK: - Proponer

    private static func rank(_ colors: [(color: SIMD3<Float>, weight: Int)]) -> [Tint] {
        var groups: [(color: SIMD3<Float>, weight: Int, best: Int)] = []
        for entry in colors where RGB.luminance(entry.color) < 0.94 {
            // Los tonos vivos dicen más de una marca que los grises.
            let weight = RGB.saturation(entry.color) > 0.15 ? entry.weight * 3 : entry.weight
            if let index = groups.firstIndex(where: { RGB.distance($0.color, entry.color) < 0.12 }) {
                groups[index].weight += weight
                if weight > groups[index].best { groups[index].color = entry.color; groups[index].best = weight }
            } else {
                groups.append((entry.color, weight, weight))
            }
        }
        return groups.sorted { ($0.weight, RGB.hex($0.color)) > ($1.weight, RGB.hex($1.color)) }.prefix(6).map { Tint(hex: RGB.hex($0.color)) }
    }

    private static func presets(_ logos: [(name: String, url: URL, image: ImportedImage)], tints: [Tint]) -> [Preset] {
        var used: [String: Int] = [:]
        return logos.map { name, url, image in
            var glyph = image.glyph
            glyph.engraved = glyph.hasTransparency && image.isMonochrome
            let tint: Tint
            if glyph.engraved {
                tint = tints.first ?? .niebla
            } else {
                // El logotipo conserva sus colores: la carpeta no puede tener el mismo.
                let options = tints + [.lino, .grafito]
                tint = options.first { option in
                    image.colors.prefix(2).allSatisfy { RGB.distance($0, option.rgb!) > 0.35 }
                } ?? .lino
            }
            used[name, default: 0] += 1
            let title = used[name]! > 1 ? "\(name) \(used[name]!)" : name
            return Preset(id: "proyecto-\(url.path)", name: title, style: IconStyle(tint: tint, glyph: .image(glyph)))
        }
    }
}
