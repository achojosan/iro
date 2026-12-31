import AppKit

/// Lee un `.icon` de Icon Composer: sus capas, sin el fondo, y el color de ese fondo.
nonisolated enum IconComposerFile {
    static func read(_ url: URL) -> (image: NSImage, background: SIMD3<Float>?)? {
        guard let data = try? Data(contentsOf: url.appending(path: "icon.json")),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let groups = root["groups"] as? [[String: Any]] else { return nil }

        let image = NSImage(size: NSSize(width: 1024, height: 1024))
        image.lockFocus()
        var drawn = false
        // El archivo lista las capas de arriba abajo.
        for layer in groups.flatMap({ $0["layers"] as? [[String: Any]] ?? [] }).reversed() where layer["hidden"] as? Bool != true {
            guard let name = layer["image-name"] as? String,
                  let source = NSImage(contentsOf: url.appending(path: "Assets/\(name)")) else { continue }
            let position = layer["position"] as? [String: Any]
            let scale = position?["scale"] as? Double ?? 1
            let offset = position?["translation-in-points"] as? [Double] ?? [0, 0]
            let size = NSSize(width: source.size.width * scale, height: source.size.height * scale)
            let frame = NSRect(x: 512 - size.width / 2 + (offset.first ?? 0), y: 512 - size.height / 2 - (offset.last ?? 0),
                               width: size.width, height: size.height)
            if let color = fill(of: layer) {
                let tinted = NSImage(size: source.size, flipped: false) { rect in
                    source.draw(in: rect)
                    NSColor(srgbRed: CGFloat(color.x), green: CGFloat(color.y), blue: CGFloat(color.z), alpha: 1).set()
                    rect.fill(using: .sourceIn)
                    return true
                }
                tinted.draw(in: frame)
            } else {
                source.draw(in: frame)
            }
            drawn = true
        }
        image.unlockFocus()
        return drawn ? (image, fill(of: root)) : nil
    }

    private static func fill(of node: [String: Any]) -> SIMD3<Float>? {
        let specializations = node["fill-specializations"] as? [[String: Any]]
        let value = node["fill"] ?? (specializations?.first { $0["appearance"] == nil })?["value"]
        guard let fill = value as? [String: Any] else { return nil }
        let text = fill["solid"] as? String ?? fill["automatic-gradient"] as? String
            ?? (fill["linear-gradient"] as? [String])?.first
        return text.flatMap(color)
    }

    /// `srgb:0.1,0.2,0.3,1` o `extended-gray:1,1`
    private static func color(_ text: String) -> SIMD3<Float>? {
        let parts = text.split(separator: ":")
        guard parts.count == 2 else { return nil }
        let numbers = parts[1].split(separator: ",").compactMap { Float($0.trimmingCharacters(in: .whitespaces)) }
        if parts[0].contains("gray") { return numbers.first.map { SIMD3(repeating: $0) } }
        return numbers.count >= 3 ? SIMD3(numbers[0], numbers[1], numbers[2]) : nil
    }
}
