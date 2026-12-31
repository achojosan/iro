import SwiftUI

/// El símbolo de Iro: い, la primera letra de いろ, «color». El trazo grande recoge y el pequeño pone el color.
/// Los contornos de `AppIcon.icon` salen de estas mismas líneas, con un grosor de 34 sobre 256.
struct BrandStroke: Shape {
    enum Part { case hold, color }
    let part: Part

    nonisolated static let thickness: CGFloat = 34.0 / 256

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        switch part {
        case .hold:
            path.move(to: CGPoint(x: 72, y: 66))
            path.addCurve(to: CGPoint(x: 98, y: 190), control1: CGPoint(x: 56, y: 122), control2: CGPoint(x: 64, y: 190))
            path.addCurve(to: CGPoint(x: 136, y: 158), control1: CGPoint(x: 116, y: 190), control2: CGPoint(x: 128, y: 176))
        case .color:
            path.move(to: CGPoint(x: 170, y: 80))
            path.addCurve(to: CGPoint(x: 192, y: 152), control1: CGPoint(x: 188, y: 98), control2: CGPoint(x: 196, y: 124))
        }
        return path.applying(CGAffineTransform(scaleX: rect.width / 256, y: rect.height / 256))
    }
}

/// Pasos del arranque, en orden.
enum LaunchStep: Int, Comparable {
    /// Ventana en blanco.
    case blank
    /// Se escribe la letra, trazo a trazo.
    case hold, color
    /// El color del segundo trazo tiñe la ventana.
    case dye
    /// La letra deja paso a la carpeta.
    case open

    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

struct LaunchMark: View {
    let step: LaunchStep
    /// Hacia dónde se retira la letra: el sitio que ocupará la carpeta.
    let exit: CGSize

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let side: CGFloat = 200
        ZStack {
            stroke(.hold, drawn: step >= .hold, color: Color("Trazo"), animation: .timingCurve(0.45, 0, 0.15, 1, duration: 0.46))
            stroke(.color, drawn: step >= .color, color: Color(.sRGB, red: 0.753, green: 0.541, blue: 0.431),
                   animation: .timingCurve(0.3, 0, 0.2, 1, duration: 0.3))
        }
        .frame(width: side, height: side)
        .scaleEffect(step == .open && !reduceMotion ? 0.72 : 1)
        .offset(step == .open && !reduceMotion ? exit : .zero)
        .animation(Motion.scene, value: step)
        .opacity(step == .open ? 0 : 1)
        .animation(.easeOut(duration: 0.26), value: step)
        .accessibilityElement()
        .accessibilityLabel("Iro")
        .accessibilityHidden(step == .open)
    }

    @ViewBuilder
    private func stroke(_ part: BrandStroke.Part, drawn: Bool, color: Color, animation: Animation) -> some View {
        let style = StrokeStyle(lineWidth: BrandStroke.thickness * 200, lineCap: .round)
        BrandStroke(part: part)
            .trim(from: 0, to: drawn || reduceMotion ? 1 : 0.001)
            .stroke(color, style: style)
            // Un trazo de longitud cero dejaría a la vista su punta redonda.
            .opacity(drawn ? 1 : 0)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : animation, value: drawn)
    }
}
