import SwiftUI

/// Un solo vocabulario de movimiento para toda la app: breve, con poco rebote.
enum Motion {
    /// Respuesta directa a un gesto: pasar por encima, pulsar, elegir.
    static let quick = Animation.spring(duration: 0.26, bounce: 0.16)
    /// Cambios de contenido.
    static let smooth = Animation.smooth(duration: 0.34)
    /// Cambios de escena: abrir la ventana, recibir una carpeta.
    static let scene = Animation.smooth(duration: 0.62)
}

/// Pose de la carpeta grande en cada fotograma.
struct FolderPose {
    var scale = 1.0
    var lift = 0.0
    var tilt = 0.0
}

/// Botón sin adornos que cede un poco al pulsarlo.
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.7 : 1)
            .animation(Motion.quick, value: configuration.isPressed)
    }
}

extension View {
    /// Entrada escalonada de las piezas de la ventana cuando termina el arranque.
    func enters(_ isOpen: Bool, after delay: Double = 0, offset: CGSize = CGSize(width: 0, height: 18)) -> some View {
        modifier(Entrance(isOpen: isOpen, delay: delay, offset: offset))
    }
}

private struct Entrance: ViewModifier {
    let isOpen: Bool
    let delay: Double
    let offset: CGSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isOpen ? 1 : 0)
            .offset(isOpen || reduceMotion ? .zero : offset)
            .animation(Motion.scene.delay(reduceMotion ? 0 : delay), value: isOpen)
    }
}
