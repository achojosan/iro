import Foundation

/// Encuentra en el código los colores que un proyecto declara como suyos.
nonisolated enum ColorParser {
    struct Match { let color: SIMD3<Float>; let weight: Int }

    /// `--color-primary: #…`, `primary: '#…'`, `<color name="colorPrimary">#…`, `val Primary = Color(0xFF…)`
    static func namedColors(in text: String) -> [Match] {
        // Se busca desde la palabra clave y el principio del nombre se lee hacia atrás:
        // así un archivo minificado de una sola línea no dispara el tiempo de búsqueda.
        let range = NSRange(text.startIndex..., in: text)
        return expression.matches(in: text, range: range).compactMap { match in
            guard let keyword = Range(match.range(at: 1), in: text), let value = Range(match.range(at: 2), in: text) else { return nil }
            // En los recursos de Android (`>#AARRGGBB<`) la transparencia va delante; en CSS, detrás.
            let isAndroid = text[..<value.lowerBound].last == ">"
            guard let color = color(from: String(text[value]), alphaFirst: isAndroid) else { return nil }
            let prefix = text[..<keyword.lowerBound].suffix(24).reversed().prefix { $0.isLetter || $0.isNumber || "-_".contains($0) }
            let name = (String(prefix.reversed()) + text[keyword]).lowercased()
            return Match(color: color, weight: secondary.contains(where: name.contains) ? 1 : 4)
        }
    }

    /// «primary-foreground» es el texto que va encima, no el color de la marca.
    private static let secondary = ["foreground", "text", "hover", "contrast", "on-", "onprimary", "soft", "muted", "light", "dark",
                                    "-fg", "border", "ring", "container", "sidebar"]

    private static let expression = try! NSRegularExpression(pattern: [
        ##"((?:primary|brand|accent|theme[-_]?color|marca|acento)[a-z0-9_-]{0,30})["'`]?"##,
        ##"(?:\s{0,4}[:=]\s{0,8}|\s{1,4}content=|>\s{0,4})["'`]?"##,
        ##"(#[0-9a-f]{3,8}\b|(?:rgb|hsl|oklch)a?\([^)]{3,60}\)|(?:Color\s?\(\s?)?0x[0-9a-f]{6,8}"##,
        ##"|[0-9.]{1,7}(?:deg)?\s[0-9.]{1,7}%\s[0-9.]{1,7}%)"##,
    ].joined(), options: .caseInsensitive)

    static func color(from value: String, alphaFirst: Bool = false) -> SIMD3<Float>? {
        let value = value.trimmingCharacters(in: .whitespaces).lowercased()
        if value.hasPrefix("#") { return hex(String(value.dropFirst()), alphaFirst: alphaFirst) }
        if let range = value.range(of: "0x") { return hex(String(value[range.upperBound...]), alphaFirst: true) }

        let numbers = value.matches(of: /-?[0-9]*\.?[0-9]+/).compactMap { Float($0.output) }
        guard numbers.count >= 3 else { return nil }
        if value.hasPrefix("rgb") { return SIMD3(numbers[0], numbers[1], numbers[2]) / 255 }
        if value.hasPrefix("oklch") {
            let lightness = value.contains(/\(\s*[0-9.]+%/) ? numbers[0] / 100 : numbers[0]
            return oklch(lightness, numbers[1], numbers[2])
        }
        return hsl(numbers[0], numbers[1] / 100, numbers[2] / 100)
    }

    private static func hex(_ digits: String, alphaFirst: Bool) -> SIMD3<Float>? {
        var digits = digits
        if digits.count == 3 || digits.count == 4 { digits = digits.prefix(3).map { "\($0)\($0)" }.joined() }
        if digits.count == 8 { digits = String(alphaFirst ? digits.suffix(6) : digits.prefix(6)) }
        guard digits.count == 6, let value = Int(digits, radix: 16) else { return nil }
        return RGB.color(value)
    }

    private static func hsl(_ h: Float, _ s: Float, _ l: Float) -> SIMD3<Float> {
        func channel(_ n: Float) -> Float {
            let k = (n + h / 30).truncatingRemainder(dividingBy: 12)
            return l - s * min(l, 1 - l) * max(-1, min(k - 3, 9 - k, 1))
        }
        return SIMD3(channel(0), channel(8), channel(4))
    }

    private static func oklch(_ l: Float, _ c: Float, _ h: Float) -> SIMD3<Float> {
        let a = c * cos(h * .pi / 180), b = c * sin(h * .pi / 180)
        let x = pow(l + 0.3963377774 * a + 0.2158037573 * b, 3)
        let y = pow(l - 0.1055613458 * a - 0.0638541728 * b, 3)
        let z = pow(l - 0.0894841775 * a - 1.2914855480 * b, 3)
        let linear = SIMD3(4.0767416621 * x - 3.3077115913 * y + 0.2309699292 * z,
                           -1.2684380046 * x + 2.6097574011 * y - 0.3413193965 * z,
                           -0.0041960863 * x - 0.7034186147 * y + 1.7076147010 * z)
        func encode(_ v: Float) -> Float {
            let v = min(max(v, 0), 1)
            return v <= 0.0031308 ? 12.92 * v : 1.055 * pow(v, 1 / 2.4) - 0.055
        }
        return SIMD3(encode(linear.x), encode(linear.y), encode(linear.z))
    }

    /// Color de un `Contents.json` de un catálogo de Xcode, en su variante clara.
    static func catalogColor(_ data: Data) -> SIMD3<Float>? {
        struct Catalog: Decodable {
            struct Entry: Decodable { let color: Value?; let appearances: [[String: String]]? }
            struct Value: Decodable { let components: [String: String]? }
            let colors: [Entry]
        }
        guard let entries = try? JSONDecoder().decode(Catalog.self, from: data).colors,
              let components = (entries.first { $0.appearances == nil && $0.color?.components != nil }
                                ?? entries.first { $0.color?.components != nil })?.color?.components else { return nil }
        func component(_ name: String) -> Float? {
            guard let text = components[name] ?? components["white"] else { return nil }
            if text.lowercased().hasPrefix("0x") { return Int(text.dropFirst(2), radix: 16).map { Float($0) / 255 } }
            return Float(text).map { text.contains(".") ? $0 : $0 / 255 }
        }
        guard let r = component("red"), let g = component("green"), let b = component("blue") else { return nil }
        return SIMD3(r, g, b)
    }
}
