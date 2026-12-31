import SwiftUI

/// La carpeta tal como quedará, sus pigmentos y las acciones.
struct StageView: View {
    let isTargeted: Bool
    let isOpen: Bool

    @Environment(Studio.self) private var studio

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                Spacer(minLength: 28)
                FolderPreview(style: studio.style, isMixing: studio.isMixing, isTargeted: isTargeted, arrivals: studio.arrivals, stamps: studio.stamps)
                    .frame(width: side(in: proxy.size), height: side(in: proxy.size))
                    .scaleEffect(isOpen ? 1 : 0.86)
                    .enters(isOpen, offset: CGSize(width: 0, height: 26))
                title
                    .enters(isOpen, after: 0.08)
                Spacer(minLength: 20)
                PigmentRail(isOpen: isOpen)
                Spacer(minLength: 20)
                ActionBar()
                    .enters(isOpen, after: 0.2)
                    .padding(.bottom, 30)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func side(in size: CGSize) -> CGFloat {
        max(160, min(size.width * 0.66, size.height * 0.46, 340))
    }

    private var title: some View {
        VStack(spacing: 4) {
            Text(isTargeted ? "Suéltala aquí" : studio.folderTitle)
                .font(.system(size: 26, weight: .medium))
                .fontWidth(.expanded)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .truncationMode(.middle)
                .contentTransition(.numericText())
            Text(studio.folderDetail)
                .font(.callout)
                .foregroundStyle(.primary.opacity(0.62))
                .lineLimit(1)
                .truncationMode(.middle)
                .help(studio.folderDetail)
        }
        .padding(.horizontal, 28)
        .animation(Motion.smooth, value: studio.folders)
    }
}

// MARK: - Acciones

/// Sin carpeta hay un solo botón; al llegar una, el cristal se separa en las tres acciones.
private struct ActionBar: View {
    @Environment(Studio.self) private var studio
    @Environment(\.undoManager) private var undoManager
    @Namespace private var glass

    /// El botón principal también se tiñe con la carpeta.
    private var ink: Color { FolderIconRenderer.ink(of: studio.style.tint) }

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 12) {
                if studio.folders.isEmpty {
                    Button("Elegir carpeta…") { studio.chooseFolders() }
                        .buttonStyle(.glassProminent)
                        .tint(ink)
                        .glassEffectID("principal", in: glass)
                } else {
                    Button("Cambiar…") { studio.chooseFolders() }
                        .buttonStyle(.glass)
                        .glassEffectID("cambiar", in: glass)
                        .help("Elegir otra carpeta")
                    Button { studio.apply(undo: undoManager) } label: {
                        Label(studio.outcome == .applied ? "Aplicado" : "Aplicar",
                              systemImage: studio.outcome == .applied ? "checkmark" : "arrow.down.to.line")
                            .contentTransition(.symbolEffect(.replace))
                            .frame(minWidth: 92)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(ink)
                    .glassEffectID("principal", in: glass)
                    Button { studio.restore(undo: undoManager) } label: {
                        Text(studio.outcome == .restored ? "Restaurado" : "Restaurar")
                            .contentTransition(.opacity)
                    }
                    .buttonStyle(.glass)
                    .glassEffectID("restaurar", in: glass)
                    .help("Volver al icono original")
                }
            }
        }
        .controlSize(.extraLarge)
        .animation(Motion.smooth, value: studio.outcome)
        .animation(Motion.scene, value: studio.folders.isEmpty)
        .sensoryFeedback(.levelChange, trigger: studio.stamps)
        // Suena también al aplicar dos veces seguidas, pero no al restaurar ni al deshacer.
        .onChange(of: studio.stamps) { if studio.outcome == .applied { AppliedSound.play() } }
        .onChange(of: studio.outcome) { _, outcome in
            guard let outcome else { return }
            AccessibilityNotification.Announcement(outcome == .applied ? "Icono aplicado" : "Icono restaurado").post()
        }
    }
}

// MARK: - Carpeta

/// La carpeta grande. Llega volando desde la bandeja, se tiñe al cambiar de color,
/// se levanta al arrastrar algo encima y acusa el golpe cuando se aplica el icono.
private struct FolderPreview: View {
    let style: IconStyle
    let isMixing: Bool
    let isTargeted: Bool
    let arrivals: Int
    let stamps: Int

    @Environment(Shelf.self) private var shelf
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: IconStyle?
    @State private var previous: IconStyle?
    @State private var arrival = Arrival.fade
    @State private var count = 0
    @State private var frame = CGRect.zero
    @State private var pointer = CGSize.zero

    var body: some View {
        ZStack {
            // Lo anterior queda debajo, opaco, para que el cambio no claree la carpeta.
            if let previous {
                if case .flight = arrival {
                    Leaving { folder(previous) }.id(count)
                } else {
                    folder(previous)
                }
            }
            Arriving(arrival: arrival) { folder(shown ?? style) }.id(count)
        }
        .onChange(of: style) { old, new in
            if isMixing {
                previous = nil
                shown = new
                return
            }
            arrival = kind(from: old, to: new)
            shelf.origin = nil
            previous = old
            shown = new
            count += 1
        }
        .modifier(Keyframed(trigger: arrivals, enabled: !reduceMotion, keyframes: .arrival))
        .modifier(Keyframed(trigger: stamps, enabled: !reduceMotion, keyframes: .stamp))
        .scaleEffect(isTargeted && !reduceMotion ? 1.07 : 1)
        .offset(y: isTargeted && !reduceMotion ? -8 : 0)
        // Sigue un poco al puntero, como un objeto que se tiene entre manos.
        .rotation3DEffect(.degrees(pointer.width * 7), axis: (0, 1, 0), perspective: 0.5)
        .rotation3DEffect(.degrees(-pointer.height * 5), axis: (1, 0, 0), perspective: 0.5)
        .background(alignment: .bottom) {
            Ripple(trigger: reduceMotion ? 0 : stamps, color: FolderIconRenderer.color(of: style.tint))
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(ContentView.space)) } action: { frame = $0 }
        .onContinuousHover { phase in
            guard !reduceMotion, frame.width > 0 else { return }
            withAnimation(.smooth(duration: 0.3)) {
                pointer = switch phase {
                case .active(let point): CGSize(width: point.x / frame.width - 0.5, height: point.y / frame.height - 0.5)
                case .ended: .zero
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Vista previa del icono")
    }

    private func kind(from old: IconStyle, to new: IconStyle) -> Arrival {
        if let origin = shelf.origin, frame.width > 0 {
            return .flight(offset: CGSize(width: origin.midX - frame.midX, height: origin.midY - frame.midY),
                           scale: origin.width / frame.width)
        }
        return old.glyph == new.glyph ? .dye : .fade
    }

    private func folder(_ style: IconStyle) -> some View {
        Image(decorative: FolderIconRenderer.render(style, pixels: isMixing ? 512 : 1024, keeping: !isMixing), scale: 1)
            .resizable()
            .interpolation(.high)
    }
}

/// La carpeta que deja su sitio a otra se hunde un poco y se desvanece.
private struct Leaving<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var isGone = false

    var body: some View {
        content
            .scaleEffect(isGone ? 0.9 : 1, anchor: .bottom)
            .opacity(isGone ? 0 : 1)
            .onAppear { withAnimation(.easeOut(duration: 0.2)) { isGone = true } }
    }
}

/// Onda que se abre a los pies de la carpeta al aplicar el icono.
private struct Ripple: View {
    let trigger: Int
    let color: Color

    private struct Wave { var scale = 0.5; var opacity = 0.0 }

    var body: some View {
        Ellipse()
            .stroke(color, lineWidth: 2.5)
            .aspectRatio(4.6, contentMode: .fit)
            .keyframeAnimator(initialValue: Wave(), trigger: trigger) { view, wave in
                view.scaleEffect(wave.scale).opacity(wave.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    LinearKeyframe(0.6, duration: 0.09)
                    CubicKeyframe(1.55, duration: 0.7)
                }
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0, duration: 0.09)
                    LinearKeyframe(0.85, duration: 0.06)
                    CubicKeyframe(0, duration: 0.64)
                }
            }
            .allowsHitTesting(false)
    }
}

private struct Keyframed: ViewModifier {
    enum Kind { case arrival, stamp }

    let trigger: Int
    let enabled: Bool
    let keyframes: Kind

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: FolderPose(), trigger: enabled ? trigger : 0) { view, pose in
            view
                .scaleEffect(pose.scale, anchor: .bottom)
                .rotationEffect(.degrees(pose.tilt), anchor: .bottom)
                .offset(y: pose.lift)
        } keyframes: { _ in
            // Al llegar cae y se asienta; al aplicar se hunde un instante, como un sello.
            KeyframeTrack(\.scale) {
                CubicKeyframe(keyframes == .arrival ? 1.03 : 0.93, duration: 0.11)
                SpringKeyframe(1, duration: 0.5, spring: .init(duration: 0.36, bounce: 0.34))
            }
            KeyframeTrack(\.lift) {
                CubicKeyframe(keyframes == .arrival ? -14 : 0, duration: 0.11)
                SpringKeyframe(0, duration: 0.5, spring: .init(duration: 0.34, bounce: 0.3))
            }
            KeyframeTrack(\.tilt) {
                CubicKeyframe(keyframes == .arrival ? -1.6 : 0, duration: 0.13)
                SpringKeyframe(0, duration: 0.5, spring: .init(duration: 0.38, bounce: 0.36))
            }
        }
    }
}
