import Foundation

/// Todo lo que define el aspecto de una carpeta: su color y lo que lleva grabado.
nonisolated struct IconStyle: Codable, Hashable, Sendable {
    var tint: Tint = .original
    var glyph: Glyph = .none
}

nonisolated enum Glyph: Codable, Hashable, Sendable {
    case none
    case symbol(String)
    case emoji(String)
    case image(ImageGlyph)
}

nonisolated struct ImageGlyph: Codable, Hashable, Sendable {
    var png: Data
    /// Usa la silueta de la imagen, en el tono de la carpeta, en lugar de sus colores.
    var engraved = false
    /// Una imagen sin transparencia no tiene silueta que grabar.
    var hasTransparency: Bool
}

/// Color de la carpeta: el del sistema, uno de los de Iro o el de un proyecto.
nonisolated struct Tint: Codable, Hashable, Identifiable, Sendable {
    /// Color del frontal en sRGB (0xRRGGBB). `nil` conserva el del sistema.
    let hex: Int?

    var id: Self { self }
    var rgb: SIMD3<Float>? { hex.map(RGB.color) }

    static let original = Tint(hex: nil)
    // Apagados a propósito: distinguen carpetas sin llenar el Finder de ruido.
    static let niebla = Tint(hex: 0x9DB1C2)
    static let salvia = Tint(hex: 0x9FB29C)
    static let lino = Tint(hex: 0xD6D1C6)
    static let arena = Tint(hex: 0xD3C09A)
    static let arcilla = Tint(hex: 0xC99C84)
    static let rosa = Tint(hex: 0xD0A7AB)
    static let malva = Tint(hex: 0xABA2C0)
    static let grafito = Tint(hex: 0x7E8389)

    static let palette: [(tint: Tint, name: String)] = [
        (original, "Original"), (niebla, "Niebla"), (salvia, "Salvia"), (lino, "Lino"), (arena, "Arena"),
        (arcilla, "Arcilla"), (rosa, "Rosa palo"), (malva, "Malva"), (grafito, "Grafito"),
    ]

    var name: String {
        Self.palette.first { $0.tint == self }?.name ?? String(format: "#%06X", hex ?? 0)
    }
}

/// Cuentas con colores sRGB de 0 a 1.
nonisolated enum RGB {
    static func color(_ hex: Int) -> SIMD3<Float> {
        SIMD3(Float(hex >> 16 & 0xFF), Float(hex >> 8 & 0xFF), Float(hex & 0xFF)) / 255
    }

    static func hex(_ c: SIMD3<Float>) -> Int {
        let v = (c.clamped(lowerBound: .zero, upperBound: .one) * 255).rounded(.toNearestOrAwayFromZero)
        return Int(v.x) << 16 | Int(v.y) << 8 | Int(v.z)
    }

    static func luminance(_ c: SIMD3<Float>) -> Float {
        0.2126 * c.x + 0.7152 * c.y + 0.0722 * c.z
    }

    static func distance(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
        let d = a - b
        return (d * d).sum().squareRoot()
    }

    static func saturation(_ c: SIMD3<Float>) -> Float { c.max() - c.min() }
}
