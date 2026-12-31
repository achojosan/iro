import SwiftUI

/// La galería, sobre el mismo fondo que la carpeta: todo lo que se le puede poner.
struct TrayView: View {
    @Environment(Studio.self) private var studio

    private var query: String {
        studio.section.isSearchable ? studio.query.trimmingCharacters(in: .whitespaces) : ""
    }

    var body: some View {
        ZStack {
            switch studio.section {
            case .image: ImagePane().transition(.gallery)
            case let section where !query.isEmpty: SearchResults(query: query, section: section).id(section).transition(.gallery)
            case .presets: PresetsGallery().transition(.gallery)
            case .symbols: SymbolsGallery().transition(.gallery)
            case .emoji: EmojiGallery().transition(.gallery)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(Motion.smooth, value: query.isEmpty)
        .animation(Motion.smooth, value: studio.section)
        .safeAreaBar(edge: .top) { TrayHeader() }
    }
}

/// Secciones y, debajo, el buscador, que filtra solo la sección abierta.
private struct TrayHeader: View {
    @Environment(Studio.self) private var studio
    @State private var isSearching = false
    @FocusState private var isFocused: Bool

    var body: some View {
        @Bindable var studio = studio
        VStack(spacing: 10) {
            HStack(spacing: 2) {
                SectionTabs()
                Spacer(minLength: 0)
                Button("Guardar en Tuyos", systemImage: "bookmark") { studio.isSaving = true }
                    .help("Guardar este icono en Tuyos")
                    .popover(isPresented: $studio.isSaving, arrowEdge: .bottom) {
                        SavePresetView { name in
                            withAnimation(Motion.smooth) {
                                studio.save(named: name)
                                studio.section = .presets
                            }
                            closeSearch()
                        }
                    }
                Button(isSearching ? "Cerrar la búsqueda" : "Buscar", systemImage: isSearching ? "xmark" : "magnifyingglass") {
                    if isSearching { closeSearch() } else { withAnimation(Motion.smooth) { isSearching = true } }
                }
                .contentTransition(.symbolEffect(.replace))
                .keyboardShortcut("f")
                .help(isSearching ? "Cerrar la búsqueda" : "Buscar en \(studio.section.rawValue)")
                .disabled(!studio.section.isSearchable)
                .opacity(studio.section.isSearchable ? 1 : 0.3)
            }
            .buttonStyle(RoundIconStyle())

            if isSearching {
                TextField("Buscar en \(studio.section.rawValue)", text: $studio.query)
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(.primary.opacity(0.07), in: .capsule)
                    .onAppear { isFocused = true }
                    .onExitCommand(perform: closeSearch)
                    .transition(.opacity.combined(with: .offset(y: -8)))
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 18)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .animation(Motion.smooth, value: studio.section)
        // La búsqueda sigue abierta al cambiar de sección, salvo en Imagen, donde no hay nada que buscar.
        .onChange(of: studio.section) { _, section in
            if section.isSearchable { isFocused = isSearching } else { closeSearch() }
        }
    }

    private func closeSearch() {
        withAnimation(Motion.smooth) {
            studio.query = ""
            isSearching = false
        }
    }
}

/// Las secciones, escritas sin caja. La abierta lleva debajo el mismo punto que el color elegido.
private struct SectionTabs: View {
    @Environment(Studio.self) private var studio
    @Namespace private var namespace
    @State private var hovered: Studio.Section?

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Studio.Section.allCases) { section in
                let isSelected = studio.section == section
                Button { withAnimation(Motion.smooth) { studio.section = section } } label: {
                    VStack(spacing: 4) {
                        Text(section.rawValue)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.primary.opacity(isSelected ? 1 : hovered == section ? 0.8 : 0.58))
                        ZStack {
                            if isSelected {
                                Circle().fill(.primary.opacity(0.7)).matchedGeometryEffect(id: "abierta", in: namespace)
                            }
                        }
                        .frame(width: 5, height: 5)
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 9)
                    .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
                .onHover { inside in
                    withAnimation(Motion.quick) {
                        if inside { hovered = section } else if hovered == section { hovered = nil }
                    }
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Secciones")
    }
}

private struct RoundIconStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration) }

    private struct Face: View {
        let configuration: Configuration
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .labelStyle(.iconOnly)
                .font(.system(size: 15, weight: .medium))
                .frame(width: 34, height: 34)
                .background(.primary.opacity(configuration.isPressed ? 0.12 : isHovered ? 0.07 : 0), in: .circle)
                .contentShape(.circle)
                .onHover { isHovered = $0 }
                .animation(Motion.quick, value: isHovered)
        }
    }
}

private struct SavePresetView: View {
    let save: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        HStack {
            TextField("Nombre", text: $name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 180)
                .onSubmit(confirm)
            Button("Guardar", action: confirm)
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(16)
    }

    private func confirm() {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        dismiss()
        save(name)
    }
}

private extension AnyTransition {
    /// La pestaña nueva aparece (y su contenido sube, en `GalleryScroll`); la anterior se va antes, para no competir con ella.
    static var gallery: AnyTransition {
        .asymmetric(insertion: .opacity, removal: .opacity.animation(.easeOut(duration: 0.12)))
    }
}

// MARK: - Galerías

private struct PresetsGallery: View {
    @Environment(Studio.self) private var studio

    var body: some View {
        GalleryScroll {
            if !studio.project.presets.isEmpty {
                GallerySection("De \(studio.folderTitle)") {
                    PresetGrid { ForEach(studio.project.presets) { PresetCell(preset: $0) } }
                }
                // Espera a que el resto le haga sitio, para no aparecer encima.
                .transition(.asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.3).delay(0.2)),
                                        removal: .opacity.animation(.easeOut(duration: 0.1))))
            }
            if !studio.saved.isEmpty {
                GallerySection("Tuyos") {
                    PresetGrid {
                        ForEach(studio.saved) { preset in
                            PresetCell(preset: preset)
                                .contextMenu {
                                    Button("Eliminar", systemImage: "trash", role: .destructive) {
                                        withAnimation(Motion.smooth) { studio.delete(preset) }
                                    }
                                }
                        }
                        .reorderable()
                    }
                    .reorderContainer(for: Preset.self) { difference in
                        let target: Preset.ID? = switch difference.destination.position {
                        case .before(let id): id
                        case .end: nil
                        }
                        withAnimation(Motion.smooth) { studio.move(difference.sources, before: target) }
                    }
                }
            }
            ForEach(PresetLibrary.groups) { group in
                GallerySection(group.name) {
                    PresetGrid { ForEach(group.presets) { PresetCell(preset: $0) } }
                }
            }
        }
    }
}

private struct SymbolsGallery: View {
    var body: some View {
        GalleryScroll {
            ForEach(SymbolLibrary.groups) { group in
                GallerySection(group.name) {
                    GlyphGrid { ForEach(group.items) { SymbolCell(item: $0) } }
                }
            }
        }
    }
}

private struct EmojiGallery: View {
    @Environment(Studio.self) private var studio
    @State private var typed = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        GalleryScroll {
            HStack {
                TextField("Escribe o pega un emoji", text: $typed)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 210)
                    .focused($isFocused)
                    .onChange(of: typed) { _, text in
                        guard let last = text.last else { return }
                        // Cifras y letras también son caracteres; aquí solo valen emojis.
                        guard last.isEmoji else { typed = ""; return }
                        if text.count > 1 { typed = String(last) }
                        studio.style.glyph = .emoji(String(last))
                    }
                Button("Ver todos…") {
                    isFocused = true
                    NSApp.orderFrontCharacterPalette(nil)
                }
            }
            GlyphGrid {
                ForEach(EmojiLibrary.items) { EmojiCell(item: $0) }
            }
        }
    }
}

private struct ImagePane: View {
    @Environment(Studio.self) private var studio

    var body: some View {
        if case .image(let glyph) = studio.style.glyph, let image = NSImage(data: glyph.png) {
            VStack(spacing: 22) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 190, maxHeight: 190)
                    .id(glyph.png)
                    .transition(.blurReplace)
                    .accessibilityLabel("Imagen elegida")
                if glyph.hasTransparency {
                    Picker("Acabado", selection: Binding(
                        get: { glyph.engraved },
                        set: { engraved in
                            var glyph = glyph
                            glyph.engraved = engraved
                            studio.style.glyph = .image(glyph)
                        }
                    )) {
                        Text("Sus colores").tag(false)
                        Text("Grabada").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                }
                Button("Cambiar imagen…") { studio.chooseImage() }
            }
            .animation(Motion.smooth, value: glyph.png)
        } else {
            ContentUnavailableView {
                Label("Usa tu propia imagen", systemImage: "photo")
            } description: {
                Text("Suelta aquí un logotipo o una foto. Los PNG y SVG con fondo transparente también se pueden grabar en la carpeta.")
            } actions: {
                Button("Elegir imagen…") { studio.chooseImage() }
            }
        }
    }
}

/// Lo que encaja con la búsqueda dentro de una sección.
private struct SearchResults: View {
    let query: String
    let section: Studio.Section
    @Environment(Studio.self) private var studio

    var body: some View {
        switch section {
        case .presets:
            let found = (studio.project.presets + studio.saved + PresetLibrary.groups.flatMap(\.presets)).filter { $0.matches(query) }
            results(isEmpty: found.isEmpty) { PresetGrid { ForEach(found) { PresetCell(preset: $0) } } }
        case .symbols:
            let found = SymbolLibrary.matching(query)
            results(isEmpty: found.isEmpty) { GlyphGrid { ForEach(found) { SymbolCell(item: $0) } } }
        case .emoji:
            let found = EmojiLibrary.matching(query)
            results(isEmpty: found.isEmpty) { GlyphGrid { ForEach(found) { EmojiCell(item: $0) } } }
        case .image:
            EmptyView()
        }
    }

    @ViewBuilder
    private func results(isEmpty: Bool, @ViewBuilder content: () -> some View) -> some View {
        if isEmpty {
            ContentUnavailableView("Nada en \(section.rawValue)", systemImage: "magnifyingglass",
                                   description: Text("No hay resultados para «\(query)» en esta sección."))
        } else {
            GalleryScroll { content() }
        }
    }
}

// MARK: - Piezas

private struct GalleryScroll<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasSettled = false

    var body: some View {
        ScrollView {
            // No usar LazyVStack: con las rejillas perezosas dentro, SwiftUI (macOS 27.2) se cierra
            // al animar el cambio de pestaña.
            VStack(alignment: .leading, spacing: 26) { content }
                .padding(.leading, 12)
                .padding(.trailing, 18)
                .padding(.top, 10)
                .padding(.bottom, 20)
                // Se mueve el contenido y no el ScrollView: si no, se queda desplazado unos puntos bajo las pestañas.
                .offset(y: hasSettled || reduceMotion ? 0 : 12)
        }
        .onAppear { withAnimation(Motion.smooth) { hasSettled = true } }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }
}

private struct GallerySection<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .fontWidth(.expanded)
                .foregroundStyle(.primary.opacity(0.62))
                .padding(.leading, 8)
                .accessibilityAddTraits(.isHeader)
            content
        }
    }
}

private struct PresetGrid<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 4)], spacing: 4) { content }
    }
}

private struct GlyphGrid<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 50), spacing: 4)], spacing: 4) { content }
    }
}

private struct PresetCell: View {
    let preset: Preset
    @Environment(Studio.self) private var studio
    @Environment(Shelf.self) private var shelf
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovered = false
    @State private var place = Place()

    /// Sin observar: cambia con cada desplazamiento y no debe redibujar nada.
    private final class Place { var frame: CGRect? }

    var body: some View {
        let isSelected = studio.style == preset.style
        Button {
            guard !isSelected else { return }
            shelf.origin = place.frame
            studio.style = preset.style
        } label: {
            VStack(spacing: 2) {
                Image(decorative: FolderIconRenderer.render(preset.style, pixels: 256), scale: 1)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 72, height: 72)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(ContentView.space)) } action: { [place] in place.frame = $0 }
                    .scaleEffect(isHovered && !reduceMotion ? 1.08 : 1, anchor: .bottom)
                Text(preset.name)
                    .font(.callout)
                    .foregroundStyle(.primary.opacity(isSelected ? 1 : 0.66))
                    .lineLimit(1)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .selectionBackground(isSelected: isSelected, isHovered: false)
        }
        .buttonStyle(PressableStyle())
        .onHover { inside in withAnimation(Motion.quick) { isHovered = inside } }
        .accessibilityLabel(preset.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct SymbolCell: View {
    let item: SymbolItem
    @Environment(Studio.self) private var studio

    var body: some View {
        GlyphCell(isSelected: studio.style.glyph == .symbol(item.symbol), name: item.name) {
            studio.style.glyph = .symbol(item.symbol)
        } content: {
            Image(systemName: item.symbol).font(.system(size: 20))
        }
    }
}

private struct EmojiCell: View {
    let item: EmojiItem
    @Environment(Studio.self) private var studio

    var body: some View {
        GlyphCell(isSelected: studio.style.glyph == .emoji(item.emoji), name: item.name) {
            studio.style.glyph = .emoji(item.emoji)
        } content: {
            Text(item.emoji).font(.system(size: 25))
        }
    }
}

private struct GlyphCell<Content: View>: View {
    let isSelected: Bool
    let name: String
    let action: () -> Void
    @ViewBuilder let content: Content
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            content
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .selectionBackground(isSelected: isSelected, isHovered: isHovered)
        }
        .buttonStyle(PressableStyle())
        .onHover { isHovered = $0 }
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private extension View {
    func selectionBackground(isSelected: Bool, isHovered: Bool) -> some View {
        background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.primary.opacity(isSelected ? 0.08 : isHovered ? 0.045 : 0))
                .animation(Motion.quick, value: isSelected)
                .animation(Motion.quick, value: isHovered)
        }
        .contentShape(.rect(cornerRadius: 14))
    }
}

private extension Character {
    var isEmoji: Bool {
        guard let first = unicodeScalars.first else { return false }
        return first.properties.isEmojiPresentation
            || (first.properties.isEmoji && unicodeScalars.contains { $0.value == 0xFE0F })
    }
}
