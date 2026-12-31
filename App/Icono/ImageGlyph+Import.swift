import AppKit

/// Una imagen ya recortada, con lo que hace falta saber de ella para colocarla bien.
nonisolated struct ImportedImage: Sendable {
    var glyph: ImageGlyph
    /// Colores principales, del más al menos presente.
    var colors: [SIMD3<Float>]
    /// Miniatura para reconocer la misma imagen en archivos distintos.
    var signature: [Float]
    var isMonochrome: Bool

    /// Lee cualquier imagen que entienda macOS: PNG, SVG, ICNS, JPEG…
    init?(contentsOf url: URL) {
        guard let image = NSImage(contentsOf: url) else { return nil }
        self.init(image)
    }

    init?(_ image: NSImage) {
        guard image.size.width > 0, image.size.height > 0 else { return nil }
        let scale = 640 / max(image.size.width, image.size.height)
        let width = max(1, Int(image.size.width * scale)), height = max(1, Int(image.size.height * scale))
        guard let context = Self.context(width, height) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        image.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
        NSGraphicsContext.restoreGraphicsState()
        guard let data = context.data?.bindMemory(to: UInt8.self, capacity: width * height * 4),
              let full = context.makeImage() else { return nil }

        // Los márgenes vacíos harían que el logotipo quedara pequeño: se recortan.
        var left = width, right = -1, top = height, bottom = -1
        for y in 0..<height {
            for x in 0..<width where data[(y * width + x) * 4 + 3] > 12 {
                left = min(left, x); right = max(right, x)
                top = min(top, y); bottom = max(bottom, y)
            }
        }
        guard right >= left, bottom >= top else { return nil }
        let frame = CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
        guard let cropped = full.cropping(to: frame),
              let png = NSBitmapImageRep(cgImage: cropped).representation(using: .png, properties: [:]) else { return nil }

        var clear = 0, solid = 0
        var bins: [Int: (count: Int, sum: SIMD3<Float>)] = [:]
        for y in stride(from: top, through: bottom, by: 2) {
            for x in stride(from: left, through: right, by: 2) {
                let i = (y * width + x) * 4
                guard data[i + 3] > 200 else { clear += 1; continue }
                solid += 1
                let bin = Int(data[i] >> 5) << 6 | Int(data[i + 1] >> 5) << 3 | Int(data[i + 2] >> 5)
                let color = SIMD3(Float(data[i]), Float(data[i + 1]), Float(data[i + 2])) / Float(data[i + 3])
                bins[bin, default: (0, .zero)].count += 1
                bins[bin]!.sum += color
            }
        }
        // Las esquinas redondeadas de un icono no bastan para considerarlo una silueta.
        let hasTransparency = Double(clear) / Double(max(1, clear + solid)) > 0.12

        var colors: [SIMD3<Float>] = []
        for bin in bins.values.sorted(by: { $0.count > $1.count }) where Double(bin.count) > Double(solid) * 0.04 {
            let color = bin.sum / Float(bin.count)
            if !colors.contains(where: { RGB.distance($0, color) < 0.2 }) { colors.append(color) }
            if colors.count == 4 { break }
        }

        self.glyph = ImageGlyph(png: png, hasTransparency: hasTransparency)
        self.colors = colors
        self.isMonochrome = colors.count <= 1 || colors.allSatisfy { RGB.saturation($0) < 0.12 }
        self.signature = Self.signature(of: cropped, silhouette: hasTransparency)
    }

    func looksLike(_ other: ImportedImage) -> Bool {
        guard glyph.hasTransparency == other.glyph.hasTransparency else { return false }
        let difference = zip(signature, other.signature).reduce(Float(0)) { $0 + abs($1.0 - $1.1) }
        return difference / Float(signature.count) < 0.07
    }

    private static func signature(of image: CGImage, silhouette: Bool) -> [Float] {
        let side = 12
        guard let context = context(side, side) else { return [] }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        let data = context.data!.bindMemory(to: UInt8.self, capacity: side * side * 4)
        // De una silueta importa la forma: su versión blanca y la negra son la misma.
        return (0..<side * side).flatMap { i in
            silhouette ? [Float(data[i * 4 + 3]) / 255] : (0..<3).map { Float(data[i * 4 + $0]) / 255 }
        }
    }

    private static func context(_ width: Int, _ height: Int) -> CGContext? {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }
}
