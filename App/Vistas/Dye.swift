import SwiftUI

/// Formas de que algo nuevo ocupe el sitio de lo anterior. El color no aparece: tiñe.
enum Arrival: Equatable {
    /// Fundido simple.
    case fade
    /// El color sube desde abajo, como una tela metida en el tinte.
    case dye
    /// El color se extiende en círculo desde un punto.
    case flood(UnitPoint)
    /// La carpeta sale de la estantería: desplazamiento y escala iniciales.
    case flight(offset: CGSize, scale: CGFloat)

    var animation: Animation {
        switch self {
        case .fade: .easeOut(duration: 0.24)
        case .dye: .easeInOut(duration: 0.5)
        case .flood: .easeOut(duration: 0.85)
        case .flight: .spring(duration: 0.46, bounce: 0.18)
        }
    }
}

/// Muestra su contenido llegando de la forma indicada. Cada llegada necesita su propio `id`.
struct Arriving<Content: View>: View {
    let arrival: Arrival
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress = 0.0

    var body: some View {
        let arrival = reduceMotion ? .fade : arrival
        content
            .modifier(ArrivalEffect(arrival: arrival, progress: progress))
            .onAppear { withAnimation(arrival.animation) { progress = 1 } }
    }
}

private struct ArrivalEffect: ViewModifier, Animatable {
    let arrival: Arrival
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        switch arrival {
        case .fade:
            content.opacity(progress)
        case .dye:
            // El filo del tinte es suave y ocupa casi un tercio de la carpeta.
            content.mask {
                LinearGradient(stops: edge(softness: 0.3), startPoint: .bottom, endPoint: .top)
            }
        case .flood(let origin):
            content.mask {
                GeometryReader { proxy in
                    RadialGradient(stops: edge(softness: 0.35), center: origin, startRadius: 0,
                                   endRadius: hypot(proxy.size.width, proxy.size.height))
                }
            }
        case .flight(let offset, let scale):
            let rest = 1 - progress
            content
                .scaleEffect(scale + (1 - scale) * progress)
                .offset(x: offset.width * rest, y: offset.height * rest - sin(min(max(progress, 0), 1) * .pi) * 34)
                .opacity(min(1, 0.35 + progress * 2))
        }
    }

    private func edge(softness: Double) -> [Gradient.Stop] {
        let front = progress * (1 + softness)
        return [
            .init(color: .black, location: min(max(front - softness, 0), 1)),
            .init(color: .clear, location: min(max(front, 0), 1) + 0.0001),
        ]
    }
}

/// El aire de la ventana, teñido con el color de la carpeta. Más denso abajo, como en el *bokashi*.
struct DyedBackground: View {
    /// `nil` mientras la ventana sigue sin teñir.
    let tint: Tint?
    let origin: UnitPoint
    let isMixing: Bool

    @State private var current: Tint?
    @State private var previous: Tint?
    @State private var count = 0

    var body: some View {
        ZStack {
            Wash(tint: previous)
            Arriving(arrival: .flood(origin)) { Wash(tint: current) }.id(count)
        }
        .onChange(of: tint) { _, tint in
            previous = isMixing ? tint : current
            current = tint
            if !isMixing { count += 1 }
        }
        .accessibilityHidden(true)
    }
}

private struct Wash: View {
    let tint: Tint?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            if let tint {
                // Los colores muy oscuros se diluyen más, o el texto perdería contraste.
                let strength = scheme == .dark ? 0.26 : FolderIconRenderer.luminance(of: tint) < 0.12 ? 0.2 : 0.4
                let color = FolderIconRenderer.color(of: tint)
                LinearGradient(colors: [color.opacity(strength * 0.25), color.opacity(strength)], startPoint: .top, endPoint: .bottom)
            }
        }
    }
}
