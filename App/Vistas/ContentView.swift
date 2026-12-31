import SwiftUI

/// Una sola escena: la carpeta en el centro del espacio que ella misma tiñe y, al lado, sobre el mismo fondo, la galería de motivos.
struct ContentView: View {
    nonisolated static let space = "ventana"
    private static let trayWidth: CGFloat = 440

    @Environment(Studio.self) private var studio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = LaunchStep.blank
    @State private var isReady = false
    @State private var isTargeted = false
    @State private var shelf = Shelf()

    var body: some View {
        @Bindable var studio = studio
        let isOpen = step == .open

        ZStack {
            DyedBackground(tint: step >= .dye ? studio.style.tint : nil,
                           origin: isOpen ? UnitPoint(x: 0.28, y: 0.7) : UnitPoint(x: 0.56, y: 0.47),
                           isMixing: studio.isMixing)

            HStack(spacing: 0) {
                StageView(isTargeted: isTargeted, isOpen: isOpen)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // La carpeta elegida sale volando de la bandeja: tiene que pasar por delante.
                    .zIndex(1)
                Group {
                    if isReady { TrayView() } else { Color.clear }
                }
                .frame(width: Self.trayWidth)
                .enters(isOpen, after: 0.08, offset: CGSize(width: 56, height: 0))
            }
            .allowsHitTesting(isOpen)
            .accessibilityHidden(!isOpen)

            LaunchMark(step: step, exit: CGSize(width: -Self.trayWidth / 2, height: -70))
                .allowsHitTesting(false)

            if !isOpen {
                // Un clic salta el arranque. Desaparece después, para no estorbar al mover la ventana desde el fondo.
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { if isReady { step = .open } }
            }
        }
        .ignoresSafeArea()
        .environment(shelf)
        .coordinateSpace(.named(Self.space))
        .frame(minWidth: 900, minHeight: 600)
        .task { await launch() }
        .dropDestination(for: URL.self) { urls, _ in
            withAnimation(Motion.smooth) { studio.receive(urls) }
        } isTargeted: { targeted in
            withAnimation(Motion.quick) { isTargeted = targeted }
        }
        .alert("Algo no ha ido bien", isPresented: Binding(
            get: { studio.errorMessage != nil },
            set: { if !$0 { studio.errorMessage = nil } }
        )) {
            Button("Entendido") {}
        } message: {
            Text(studio.errorMessage ?? "")
        }
    }

    /// Mientras se escribe la letra se dibujan los iconos de la bandeja, para que la ventana se abra ya lista.
    private func launch() async {
        guard step == .blank else { return }
        async let warm: Void = FolderIconRenderer.warmUp()
        await advance(to: .hold, after: 0.12)
        await advance(to: .color, after: 0.4)
        try? await Task.sleep(for: .seconds(0.3))
        await warm
        // Montar la bandeja cuesta unos fotogramas: se hace con la letra ya escrita y quieta.
        isReady = true
        await advance(to: .dye, after: 0.06)
        await advance(to: .open, after: 0.3)
    }

    private func advance(to next: LaunchStep, after seconds: Double) async {
        try? await Task.sleep(for: .seconds(seconds))
        // Un clic puede haber adelantado el final.
        if step < next { step = next }
    }
}

/// Recuerda de qué sitio de la bandeja sale la carpeta que se acaba de elegir.
@Observable
final class Shelf {
    @ObservationIgnored var origin: CGRect?
}
