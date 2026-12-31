import SwiftUI

/// Dibuja los iconos partiendo de la carpeta del propio sistema, para que siempre
/// tengan la forma y la luz de la versión de macOS instalada.
enum FolderIconRenderer {
    /// Tamaños que el Finder pide en un icono: de 16 pt a 512 pt, en 1x y 2x.
    static let pixelSizes = [16, 32, 64, 128, 256, 512, 1024]

    private struct BaseKey: Hashable { let tint: Tint; let pixels: Int }
    private struct IconKey: Hashable { let style: IconStyle; let pixels: Int }
    private struct Base { let image: CGImage; let panel: SIMD3<Float> }

    private static var bases: [BaseKey: Base] = [:]
    private static var icons: [IconKey: CGImage] = [:]

    /// Icono completo, con una versión dibujada expresamente para cada tamaño.
    static func icon(for style: IconStyle) -> NSImage {
        multiSize { render(style, pixels: $0) }
    }

    /// Copia estática de un icono existente, para poder volver a él más tarde.
    static func snapshot(of image: NSImage) -> NSImage {
        multiSize { pixels in
            let context = makeContext(pixels)
            draw(image, in: CGRect(x: 0, y: 0, width: pixels, height: pixels), context: context)
            return context.makeImage()!
        }
    }

    /// Color del frontal, para las muestras de la interfaz.
    static func color(of tint: Tint) -> Color {
        let c = base(tint: tint, pixels: 64).panel
        return Color(.sRGB, red: Double(c.x), green: Double(c.y), blue: Double(c.z))
    }

    /// Luminancia relativa del frontal, la que se usa para medir el contraste.
    static func luminance(of tint: Tint) -> Double { linearLuminance(base(tint: tint, pixels: 64).panel) }

    /// El color de la carpeta en un tono sobre el que se lee texto blanco, para el botón principal.
    static func ink(of tint: Tint) -> Color {
        var c = base(tint: tint, pixels: 64).panel
        while linearLuminance(c) > 0.16 { c *= 0.96 }
        while linearLuminance(c) < 0.05 { c += (SIMD3(repeating: 1) - c) * 0.04 }
        return Color(.sRGB, red: Double(c.x), green: Double(c.y), blue: Double(c.z))
    }

    private static func linearLuminance(_ c: SIMD3<Float>) -> Double {
        func linear(_ v: Float) -> Double { v <= 0.04045 ? Double(v) / 12.92 : pow((Double(v) + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.x) + 0.7152 * linear(c.y) + 0.0722 * linear(c.z)
    }

    /// Dibuja por adelantado los iconos de la bandeja, uno a uno para no frenar la animación de arranque.
    static func warmUp() async {
        for preset in PresetLibrary.groups.flatMap(\.presets) {
            _ = render(preset.style, pixels: 256)
            try? await Task.sleep(for: .milliseconds(3))
        }
    }

    /// `keeping: false` no guarda el resultado; es para colores de paso, mientras se mezcla uno.
    static func render(_ style: IconStyle, pixels: Int, keeping: Bool = true) -> CGImage {
        let key = IconKey(style: style, pixels: pixels)
        if let cached = icons[key] { return cached }
        // Las imágenes propias pueden ser muchas y pesadas: no se acumulan sin límite.
        if icons.count > 600 { icons.removeAll() }

        let base = base(tint: style.tint, pixels: pixels, keeping: keeping)
        let context = makeContext(pixels)
        context.draw(base.image, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
        drawGlyph(style.glyph, panel: base.panel, pixels: pixels, in: context)

        let result = context.makeImage()!
        if keeping { icons[key] = result }
        return result
    }

    // MARK: - Carpeta

    private static func base(tint: Tint, pixels: Int, keeping: Bool = true) -> Base {
        let key = BaseKey(tint: tint, pixels: pixels)
        if let cached = bases[key] { return cached }

        let context = makeContext(pixels)
        let folder = NSWorkspace.shared.icon(for: .folder)
        draw(folder, in: CGRect(x: 0, y: 0, width: pixels, height: pixels), context: context)

        let count = pixels * pixels * 4
        let data = context.data!.bindMemory(to: UInt8.self, capacity: count)
        // Centro del frontal; el mapa de bits empieza por la fila de arriba.
        let center = (Int(Float(pixels) * 0.565) * pixels + pixels / 2) * 4
        let systemPanel = SIMD3(Float(data[center]), Float(data[center + 1]), Float(data[center + 2])) / 255

        // Un negro puro borraría las luces de la carpeta: se aclara lo justo.
        let target = tint.rgb.map { $0 + (SIMD3(repeating: 1) - $0) * max(0, 0.13 - RGB.luminance($0)) }
        if let target {
            recolor(data, count: count, reference: RGB.luminance(systemPanel), to: target)
        }
        let result = Base(image: context.makeImage()!, panel: target ?? systemPanel)
        if keeping {
            if bases.count > 300 { bases.removeAll() }
            bases[key] = result
        }
        return result
    }

    /// Conserva las luces y sombras de la carpeta y cambia solo su color.
    private static func recolor(_ data: UnsafeMutablePointer<UInt8>, count: Int, reference: Float, to target: SIMD3<Float>) {
        let reference = max(reference, 0.05)
        for i in stride(from: 0, to: count, by: 4) where data[i + 3] > 0 {
            let alpha = Float(data[i + 3]) / 255
            let source = SIMD3(Float(data[i]), Float(data[i + 1]), Float(data[i + 2])) / (255 * alpha)
            let ratio = RGB.luminance(source) / reference
            let color = ratio <= 1
                ? target * ratio
                : target + (SIMD3(repeating: 1) - target) * min((ratio - 1) * 1.3, 1)
            let output = color.clamped(lowerBound: .zero, upperBound: .one) * alpha * 255
            data[i] = UInt8(output.x)
            data[i + 1] = UInt8(output.y)
            data[i + 2] = UInt8(output.z)
        }
    }

    // MARK: - Motivo

    private static func drawGlyph(_ glyph: Glyph, panel: SIMD3<Float>, pixels: Int, in context: CGContext) {
        let side = CGFloat(pixels)
        // En tamaños pequeños el motivo ocupa más, o no se distinguiría en una lista.
        let (width, height): (CGFloat, CGFloat) = switch pixels {
        case ...32: (0.62, 0.48)
        case ...64: (0.54, 0.42)
        default: (0.48, 0.36)
        }
        let box = CGRect(x: side * (1 - width) / 2, y: side * (0.435 - height / 2),
                         width: side * width, height: side * height)

        switch glyph {
        case .none:
            break
        case .symbol(let name):
            let configuration = NSImage.SymbolConfiguration(pointSize: side * 0.4, weight: pixels <= 32 ? .bold : .semibold)
            guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration) else { return }
            engrave(panel: panel, pixels: pixels, in: context) { layer in
                draw(symbol, in: fit(symbol.size, in: box), context: layer)
            }
        case .emoji(let text):
            drawEmoji(text, in: box, context: context)
        case .image(let glyph):
            guard let image = NSImage(data: glyph.png) else { return }
            let frame = fit(image.size, in: box.insetBy(dx: 0, dy: -side * 0.02))
            if glyph.engraved && glyph.hasTransparency {
                engrave(panel: panel, pixels: pixels, in: context) { draw(image, in: frame, context: $0) }
            } else {
                context.saveGState()
                if !glyph.hasTransparency {
                    let radius = min(frame.width, frame.height) * 0.2
                    context.addPath(CGPath(roundedRect: frame, cornerWidth: radius, cornerHeight: radius, transform: nil))
                    context.clip()
                }
                draw(image, in: frame, context: context)
                context.restoreGState()
            }
        }
    }

    /// Rellena la silueta con un tono más oscuro de la carpeta y un filo de luz debajo.
    private static func engrave(panel: SIMD3<Float>, pixels: Int, in context: CGContext, shape: (CGContext) -> Void) {
        let side = CGFloat(pixels)
        func silhouette(_ color: CGColor) -> CGImage {
            let layer = makeContext(pixels)
            shape(layer)
            layer.setBlendMode(.sourceIn)
            layer.setFillColor(color)
            layer.fill(CGRect(x: 0, y: 0, width: side, height: side))
            return layer.makeImage()!
        }
        if pixels >= 64 && RGB.luminance(panel) >= 0.3 {
            let light = silhouette(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.38))
            context.draw(light, in: CGRect(x: 0, y: -max(1, side * 0.005), width: side, height: side))
        }
        // Sobre carpetas muy oscuras el grabado se aclara, o no se vería.
        let ink = RGB.luminance(panel) < 0.3
            ? panel + (SIMD3(repeating: 1) - panel) * 0.62
            : panel * (pixels <= 32 ? 0.46 : 0.54)
        let color = CGColor(srgbRed: CGFloat(ink.x), green: CGFloat(ink.y), blue: CGFloat(ink.z), alpha: 1)
        context.draw(silhouette(color), in: CGRect(x: 0, y: 0, width: side, height: side))
    }

    private static func drawEmoji(_ text: String, in box: CGRect, context: CGContext) {
        let font = NSFont(name: "Apple Color Emoji", size: box.height) ?? .systemFont(ofSize: box.height)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        context.textPosition = .zero
        let bounds = CTLineGetImageBounds(line, context)
        guard bounds.width > 0, bounds.height > 0 else { return }
        let scale = min(box.width / bounds.width, box.height / bounds.height)
        context.saveGState()
        context.translateBy(x: box.midX - bounds.midX * scale, y: box.midY - bounds.midY * scale)
        context.scaleBy(x: scale, y: scale)
        context.textPosition = .zero
        CTLineDraw(line, context)
        context.restoreGState()
    }

    // MARK: - Utilidades

    private static func multiSize(_ render: (Int) -> CGImage) -> NSImage {
        let icon = NSImage(size: NSSize(width: 512, height: 512))
        for pixels in pixelSizes {
            let image = render(pixels)
            // El mismo mapa sirve a 1x y como 2x del tamaño inmediatamente inferior.
            for points in [pixels, pixels / 2] where points >= 16 && points <= 512 && points != 64 {
                let representation = NSBitmapImageRep(cgImage: image)
                representation.size = NSSize(width: points, height: points)
                icon.addRepresentation(representation)
            }
        }
        return icon
    }

    private static func makeContext(_ pixels: Int) -> CGContext {
        let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: pixels * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.interpolationQuality = .high
        return context
    }

    private static func draw(_ image: NSImage, in rect: CGRect, context: CGContext) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSAppearance(named: .aqua)!.performAsCurrentDrawingAppearance { image.draw(in: rect) }
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func fit(_ size: CGSize, in box: CGRect) -> CGRect {
        guard size.width > 0, size.height > 0 else { return box }
        let scale = min(box.width / size.width, box.height / size.height)
        let fitted = CGSize(width: size.width * scale, height: size.height * scale)
        return CGRect(x: box.midX - fitted.width / 2, y: box.midY - fitted.height / 2,
                      width: fitted.width, height: fitted.height)
    }
}
