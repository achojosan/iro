import AppKit

/// Lee el icono adaptable de Android: la figura vectorial y el color de su fondo.
nonisolated enum AndroidIcon {
    /// `url` es el `ic_launcher.xml` de una carpeta `mipmap-anydpi…`.
    static func read(_ url: URL) -> (image: NSImage, background: SIMD3<Float>?)? {
        guard let root = xml(url), root.name == "adaptive-icon" else { return nil }
        let resources = url.deletingLastPathComponent().deletingLastPathComponent()
        func reference(_ element: String) -> String? {
            root.elements(forName: element).first?.attribute("drawable")?.split(separator: "/").last.map(String.init)
        }
        guard let name = reference("foreground"),
              let vector = xml(resources.appending(path: "drawable/\(name).xml")), vector.name == "vector",
              let image = NSImage(data: Data(svg(vector).utf8)) else { return nil }
        return (image, reference("background").flatMap { color(named: $0, in: resources) })
    }

    private static func xml(_ url: URL) -> XMLElement? {
        try? XMLDocument(contentsOf: url, options: .nodeLoadExternalEntitiesNever).rootElement()
    }

    private static func color(named name: String, in resources: URL) -> SIMD3<Float>? {
        let values = resources.appending(path: "values")
        for file in (try? FileManager.default.contentsOfDirectory(at: values, includingPropertiesForKeys: nil)) ?? [] {
            if let entry = xml(file)?.elements(forName: "color").first(where: { $0.attribute(forName: "name")?.stringValue == name }),
               let value = entry.stringValue {
                return ColorParser.color(from: value, alphaFirst: true)
            }
        }
        return nil
    }

    // MARK: - VectorDrawable a SVG

    private static func svg(_ vector: XMLElement) -> String {
        let width = vector.attribute("viewportWidth") ?? "108", height = vector.attribute("viewportHeight") ?? "108"
        return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(width)\" height=\"\(height)\" viewBox=\"0 0 \(width) \(height)\">\(body(vector))</svg>"
    }

    private static func body(_ element: XMLElement) -> String {
        (element.children ?? []).compactMap { $0 as? XMLElement }.map { child in
            func value(_ name: String, _ fallback: Double = 0) -> Double { child.attribute(name).flatMap(Double.init) ?? fallback }
            switch child.name {
            case "group":
                let x = value("pivotX"), y = value("pivotY")
                return """
                <g transform="translate(\(value("translateX") + x) \(value("translateY") + y)) rotate(\(value("rotation"))) \
                scale(\(value("scaleX", 1)) \(value("scaleY", 1))) translate(\(-x) \(-y))">\(body(child))</g>
                """
            case "path":
                guard let data = child.attribute("pathData"), !data.contains("\"") else { return "" }
                var style = "fill=\"\(paint(child.attribute("fillColor")))\" stroke=\"\(paint(child.attribute("strokeColor")))\""
                style += " stroke-width=\"\(value("strokeWidth"))\""
                for (android, svg) in [("strokeLineCap", "stroke-linecap"), ("strokeLineJoin", "stroke-linejoin")] {
                    if let option = child.attribute(android) { style += " \(svg)=\"\(option)\"" }
                }
                if child.attribute("fillType") == "evenOdd" { style += " fill-rule=\"evenodd\"" }
                return "<path d=\"\(data)\" \(style)/>"
            default: return ""
            }
        }.joined()
    }

    private static func paint(_ value: String?) -> String {
        guard let value, value.hasPrefix("#") else { return value == nil ? "none" : "#FFFFFF" }
        if value.count == 9, value.dropFirst().hasPrefix("00") { return "none" }
        return ColorParser.color(from: value, alphaFirst: true).map { String(format: "#%06X", RGB.hex($0)) } ?? "none"
    }
}

private nonisolated extension XMLElement {
    func attribute(_ name: String) -> String? { attribute(forName: "android:\(name)")?.stringValue }
}
