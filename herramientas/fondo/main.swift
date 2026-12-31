// Dibuja el fondo del instalador con las carpetas de verdad, las mismas que pinta Iro.
// Uso: fondo salida.png escala. Lo compila y lo llama `dmg.sh`.
import AppKit

let size = CGSize(width: 760, height: 520)
let scale = CGFloat(Double(CommandLine.arguments[2])!)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8,
                        bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
context.interpolationQuality = .high
context.scaleBy(x: scale, y: scale)
// Coordenadas desde arriba, como las del Finder.
context.translateBy(x: 0, y: size.height)
context.scaleBy(x: 1, y: -1)
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    let c = RGB.color(hex)
    return CGColor(colorSpace: space, components: [CGFloat(c.x), CGFloat(c.y), CGFloat(c.z), alpha])!
}

// MARK: - Aire teñido

context.setFillColor(color(0xF8F8F7))
context.fill(CGRect(origin: .zero, size: size))

/// Mancha de tinte que se pierde en el papel.
func stain(_ tint: Tint, x: CGFloat, y: CGFloat, radius: CGFloat, strength: CGFloat) {
    let steps = 12
    let colors = (0...steps).map { i -> CGColor in
        let t = CGFloat(i) / CGFloat(steps)
        return color(tint.hex!, strength * pow(1 - t, 2) * (1 + 2 * t))
    }
    let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
    let center = CGPoint(x: x, y: y)
    context.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
}

/// De izquierda a derecha: el color de cada carpeta es también el del aire que tiene encima.
let folders: [(tint: Tint, symbol: String)] = [
    (.malva, "sparkles"), (.niebla, "chevron.left.forwardslash.chevron.right"), (.salvia, "leaf.fill"),
    (.arena, "lightbulb.fill"), (.arcilla, "paintpalette.fill"), (.rosa, "heart.fill"), (.grafito, "terminal.fill"),
]
let step: CGFloat = 138

for (i, folder) in folders.enumerated() {
    stain(folder.tint, x: size.width / 2 + CGFloat(i - 3) * step, y: 540, radius: 470, strength: folder.tint == .grafito ? 0.2 : 0.5)
}

// MARK: - Carpetas

/// En abanico, con la del centro delante y las de los lados cada vez más giradas y bajas.
for i in folders.indices.sorted(by: { abs($0 - 3) > abs($1 - 3) }) {
    let side = CGFloat(i - 3)
    let width: CGFloat = 196 - abs(side) * 4
    context.saveGState()
    context.translateBy(x: size.width / 2 + side * step, y: 440 + side * side * 8)
    context.rotate(by: side * 0.075)
    context.setShadow(offset: CGSize(width: 0, height: -6 * scale), blur: 22 * scale, color: color(0x20242C, 0.26))
    context.scaleBy(x: 1, y: -1)
    let image = FolderIconRenderer.render(IconStyle(tint: folders[i].tint, glyph: .symbol(folders[i].symbol)), pixels: 1024)
    context.draw(image, in: CGRect(x: -width / 2, y: -width / 2, width: width, height: width))
    context.restoreGState()
}

// MARK: - Texto y flecha

func write(_ text: String, size points: CGFloat, weight: NSFont.Weight, width: NSFont.Width, alpha: CGFloat, y: CGFloat) {
    let font = NSFont.systemFont(ofSize: points, weight: weight, width: width)
    let line = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor(cgColor: color(0x20242C, alpha))!])
    line.draw(at: CGPoint(x: (size.width - line.size().width) / 2, y: y))
}
write("Ponle color a tus carpetas", size: 28, weight: .semibold, width: .expanded, alpha: 1, y: 36)
write("Arrastra Iro a Aplicaciones para empezar", size: 14, weight: .regular, width: .standard, alpha: 0.7, y: 77)

// La flecha se escribe como el símbolo: un trazo azul que lleva y otro, terracota, que pone el color.
context.setLineCap(.round)
context.setLineJoin(.round)
context.setLineWidth(9)
context.setStrokeColor(color(0x3F4F74))
context.move(to: CGPoint(x: 322, y: 210))
context.addCurve(to: CGPoint(x: 418, y: 195), control1: CGPoint(x: 348, y: 186), control2: CGPoint(x: 386, y: 180))
context.strokePath()
context.setStrokeColor(color(0xC08A6E))
context.move(to: CGPoint(x: 422, y: 170))
context.addQuadCurve(to: CGPoint(x: 441, y: 201), control: CGPoint(x: 430, y: 188))
context.addQuadCurve(to: CGPoint(x: 411, y: 221), control: CGPoint(x: 424, y: 209))
context.strokePath()

let image = NSBitmapImageRep(cgImage: context.makeImage()!)
image.size = size
try image.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
