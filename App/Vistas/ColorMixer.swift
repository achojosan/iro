import SwiftUI

/// Mezclador para el color propio: tono, intensidad, cuentagotas y código.
struct ColorMixer: View {
    @Environment(Studio.self) private var studio

    // Manda este estado y no el color resultante: en negro o en blanco el tono se perdería.
    @State private var hue: Double
    @State private var saturation: Double
    @State private var brightness: Double
    @State private var code: String

    init(start: Tint) {
        let color = NSColor(FolderIconRenderer.color(of: start)).usingColorSpace(.sRGB) ?? .gray
        _hue = State(initialValue: color.hueComponent)
        _saturation = State(initialValue: color.saturationComponent)
        _brightness = State(initialValue: color.brightnessComponent)
        _code = State(initialValue: Self.code(of: color))
    }

    var body: some View {
        VStack(spacing: 14) {
            shade
            hues
            HStack(spacing: 8) {
                Button("Cuentagotas", systemImage: "eyedropper", action: pickFromScreen)
                    .labelStyle(.iconOnly)
                    .help("Tomar un color de la pantalla")
                TextField("Código", text: $code)
                    .textFieldStyle(.roundedBorder)
                    .monospaced()
                    .onSubmit(useCode)
            }
        }
        .frame(width: 216)
        .padding(16)
    }

    // MARK: - Controles

    private var shade: some View {
        GeometryReader { proxy in
            let size = proxy.size
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(hue: hue, saturation: 1, brightness: 1))
                .overlay { LinearGradient(colors: [.white, .white.opacity(0)], startPoint: .leading, endPoint: .trailing) }
                .overlay { LinearGradient(colors: [.black.opacity(0), .black], startPoint: .top, endPoint: .bottom) }
                .clipShape(.rect(cornerRadius: 12, style: .continuous))
                .overlay {
                    knob(Color(hue: hue, saturation: saturation, brightness: brightness))
                        .position(x: saturation * size.width, y: (1 - brightness) * size.height)
                }
                .gesture(dragging { point in
                    saturation = clamp(point.x / size.width)
                    brightness = clamp(1 - point.y / size.height)
                })
        }
        .frame(height: 132)
        .accessibilityElement()
        .accessibilityLabel("Intensidad")
        .accessibilityValue("Saturación \(Int(saturation * 100)) %, brillo \(Int(brightness * 100)) %")
        .accessibilityAdjustableAction { direction in
            brightness = clamp(brightness + (direction == .increment ? 0.05 : -0.05))
            commit()
        }
    }

    private var hues: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(LinearGradient(colors: stride(from: 0.0, through: 1, by: 1 / 12).map { Color(hue: $0, saturation: 0.72, brightness: 0.92) },
                                     startPoint: .leading, endPoint: .trailing))
                .overlay {
                    knob(Color(hue: hue, saturation: 0.72, brightness: 0.92))
                        .position(x: hue * proxy.size.width, y: proxy.size.height / 2)
                }
                .gesture(dragging { hue = clamp($0.x / proxy.size.width) })
        }
        .frame(height: 14)
        .accessibilityElement()
        .accessibilityLabel("Tono")
        .accessibilityValue("\(Int(hue * 360)) grados")
        .accessibilityAdjustableAction { direction in
            hue = clamp(hue + (direction == .increment ? 0.03 : -0.03))
            commit()
        }
    }

    private func knob(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .strokeBorder(.white, lineWidth: 2.5)
            .frame(width: 20, height: 20)
            .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
    }

    /// Mientras se arrastra, la carpeta sigue al color al momento, sin animarlo.
    private func dragging(_ change: @escaping (CGPoint) -> Void) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                studio.isMixing = true
                change(value.location)
                commit()
            }
            .onEnded { _ in studio.isMixing = false }
    }

    // MARK: - Resultado

    private func commit() {
        code = Self.code(of: color)
        studio.useCustom(Tint(hex: Self.hex(of: color)))
    }

    private func set(_ color: NSColor) {
        guard let color = color.usingColorSpace(.sRGB) else { return }
        hue = color.hueComponent
        saturation = color.saturationComponent
        brightness = color.brightnessComponent
        commit()
    }

    private func useCode() {
        let digits = code.trimmingCharacters(in: .whitespaces).replacing("#", with: "")
        if let c = ColorParser.color(from: "#" + digits) {
            set(NSColor(srgbRed: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: 1))
        } else {
            code = Self.code(of: color)
        }
    }

    private func pickFromScreen() {
        Task {
            if let color = await NSColorSampler().sample() { set(color) }
        }
    }

    private func clamp(_ value: Double) -> Double { min(max(value, 0), 1) }

    private var color: NSColor {
        NSColor(colorSpace: .sRGB, hue: hue, saturation: saturation, brightness: brightness, alpha: 1)
    }

    private static func hex(of color: NSColor) -> Int {
        RGB.hex(SIMD3(Float(color.redComponent), Float(color.greenComponent), Float(color.blueComponent)))
    }

    private static func code(of color: NSColor) -> String { String(format: "#%06X", hex(of: color)) }
}
