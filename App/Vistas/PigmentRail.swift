import SwiftUI

/// Los colores, como barras de pigmento. Crecen al acercar el puntero y se pueden recorrer arrastrando.
struct PigmentRail: View {
    let isOpen: Bool

    private static let step: CGFloat = 25
    private static let gap: CGFloat = 18

    @Environment(Studio.self) private var studio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var namespace
    @State private var pointer: CGFloat?
    @State private var isMixerOpen = false

    private var project: [Tint] { studio.project.tints }
    private var tints: [Tint] { project + Tint.palette.map(\.tint).filter { !project.contains($0) } }

    /// El color del último hueco: el de la carpeta si no es ninguno de los demás o, si no, el último propio.
    private var custom: Tint? {
        if !tints.contains(studio.style.tint) { return studio.style.tint }
        return studio.customTint.flatMap { tints.contains($0) ? nil : $0 }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Array(tints.enumerated()), id: \.element) { index, tint in
                    pigment(tint, at: index)
                        .padding(.leading, index == project.count && index > 0 ? Self.gap : 0)
                        .transition(.scale(scale: 0.2, anchor: .bottom).combined(with: .opacity))
                }
                customPigment
            }
            .contentShape(.rect)
            .onContinuousHover { phase in
                withAnimation(.smooth(duration: 0.18)) {
                    pointer = if case .active(let point) = phase { point.x } else { nil }
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 4).onChanged { value in
                    pointer = value.location.x
                    if let tint = tint(at: value.location.x), tint != studio.style.tint { studio.style.tint = tint }
                }
            )
            .sensoryFeedback(trigger: studio.style.tint) { _, _ in studio.isMixing ? nil : .alignment }

            Text(name)
                .font(.callout)
                .foregroundStyle(.primary.opacity(0.62))
                .contentTransition(.opacity)
                .animation(Motion.quick, value: name)
                .enters(isOpen, after: 0.3, offset: .zero)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Color de la carpeta")
    }

    private var name: String {
        if let pointer, isOverCustom(pointer) { return custom.map { "\($0.name) · color propio" } ?? "Crear un color" }
        let tint = pointer.flatMap(tint(at:)) ?? studio.style.tint
        if tint == custom { return "\(tint.name) · color propio" }
        return project.contains(tint) ? "\(tint.name) · de \(studio.folderTitle)" : tint.name
    }

    private func pigment(_ tint: Tint, at index: Int) -> some View {
        bar(tint, at: index) { studio.style.tint = tint }
            .accessibilityLabel(tint.name)
    }

    /// El último hueco es de quien usa la app: vacío invita a crear un color; con color, lo elige y deja cambiarlo.
    private var customPigment: some View {
        bar(custom, at: tints.count) {
            if let custom { studio.style.tint = custom }
            isMixerOpen = true
        }
        .help(custom == nil ? "Crear un color" : "Cambiar el color propio")
        .accessibilityLabel(custom.map { "Color propio, \($0.name)" } ?? "Crear un color")
        .popover(isPresented: $isMixerOpen, arrowEdge: .top) { ColorMixer(start: studio.style.tint) }
    }

    private func bar(_ tint: Tint?, at index: Int, action: @escaping () -> Void) -> some View {
        let isSelected = tint == studio.style.tint
        return Button(action: action) {
            VStack(spacing: 7) {
                ZStack {
                    if let tint {
                        Capsule()
                            .fill(FolderIconRenderer.color(of: tint))
                            .strokeBorder(.primary.opacity(0.14), lineWidth: 0.5)
                    } else {
                        Capsule().strokeBorder(.primary.opacity(0.4), lineWidth: 1)
                        Image(systemName: "plus").font(.system(size: 8, weight: .bold)).foregroundStyle(.primary.opacity(0.6))
                    }
                }
                    .frame(width: 15, height: height(at: index, isSelected: isSelected))
                    .frame(height: 70, alignment: .bottom)
                ZStack {
                    if isSelected {
                        Circle().fill(.primary.opacity(0.7)).matchedGeometryEffect(id: "elegido", in: namespace)
                    }
                }
                .frame(width: 5, height: 5)
            }
            .frame(width: Self.step)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .animation(studio.isMixing ? nil : Motion.quick, value: studio.style.tint)
        // Al abrir la ventana brotan de izquierda a derecha.
        .scaleEffect(y: isOpen || reduceMotion ? 1 : 0.05, anchor: .bottom)
        .opacity(isOpen ? 1 : 0)
        .animation(.spring(duration: 0.5, bounce: 0.22).delay(reduceMotion ? 0 : 0.16 + Double(index) * 0.028), value: isOpen)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func height(at index: Int, isSelected: Bool) -> CGFloat {
        let base: CGFloat = isSelected ? 48 : 36
        guard let pointer, !reduceMotion else { return base }
        let distance = (pointer - center(of: index)) / 32
        return base + 20 * exp(-distance * distance)
    }

    // MARK: - Posiciones

    private func center(of index: Int) -> CGFloat {
        (CGFloat(index) + 0.5) * Self.step + (index >= project.count && !project.isEmpty ? Self.gap : 0)
    }

    private func isOverCustom(_ x: CGFloat) -> Bool { x > center(of: tints.count) - Self.step / 2 }

    private func tint(at x: CGFloat) -> Tint? {
        if isOverCustom(x) { return custom }
        return nearest(to: x)
    }

    private func nearest(to x: CGFloat) -> Tint? {
        tints.indices.min { abs(center(of: $0) - x) < abs(center(of: $1) - x) }.map { tints[$0] }
    }
}
