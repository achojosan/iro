import AppKit

/// Un icono listo para usar: nombre, color y motivo.
nonisolated struct Preset: Codable, Hashable, Identifiable, Sendable {
    let id: String
    var name: String
    var style: IconStyle
    /// Otras palabras con las que se puede encontrar.
    var keywords: String = ""

    func matches(_ query: String) -> Bool {
        name.localizedStandardContains(query) || keywords.localizedStandardContains(query)
    }
}

nonisolated struct PresetGroup: Identifiable, Sendable {
    let name: String
    let presets: [Preset]
    var id: String { name }
}

nonisolated enum PresetLibrary {
    static let groups: [PresetGroup] = [
        group("Desarrollo", [
            ("Código", "chevron.left.forwardslash.chevron.right", .niebla, "programar fuente proyecto"),
            ("Terminal", "apple.terminal", .grafito, "consola shell scripts"),
            ("Swift", "swift", .arcilla, "apple ios macos"),
            ("Web", "globe", .salvia, "internet sitio html"),
            ("Móvil", "iphone", .malva, "app android ios teléfono"),
            ("Servidor", "server.rack", .grafito, "backend api hosting"),
            ("Datos", "cylinder.split.1x2", .niebla, "base de datos sql"),
            ("IA", "sparkles", .malva, "inteligencia artificial modelos"),
            ("Paquetes", "shippingbox", .arena, "librerías dependencias"),
            ("Pruebas", "testtube.2", .salvia, "test laboratorio experimentos"),
            ("Errores", "ladybug", .rosa, "bugs fallos"),
            ("Herramientas", "hammer", .lino, "utilidades build"),
        ]),
        group("Trabajo", [
            ("Proyectos", "square.stack.3d.up", .niebla, "capas"),
            ("Documentos", "doc.text", .lino, "textos archivos"),
            ("Clientes", "person.2", .arcilla, "personas equipo"),
            ("Facturas", "eurosign", .salvia, "dinero contabilidad"),
            ("Informes", "chart.bar", .malva, "gráficos estadísticas"),
            ("Reuniones", "calendar", .rosa, "agenda citas"),
            ("Contratos", "signature", .arena, "firma legal"),
            ("Ideas", "lightbulb", .arena, "notas inspiración"),
        ]),
        group("Creatividad", [
            ("Diseño", "paintbrush.pointed", .rosa, "arte ilustración"),
            ("Fotos", "camera", .grafito, "imágenes fotografía"),
            ("Imágenes", "photo", .niebla, "galería"),
            ("Vídeo", "film", .malva, "películas edición"),
            ("Música", "music.note", .arcilla, "canciones audio"),
            ("Pódcast", "microphone", .salvia, "voz grabaciones"),
            ("Tipografías", "textformat", .lino, "fuentes letras"),
            ("3D", "cube", .arena, "modelos blender"),
        ]),
        group("Personal", [
            ("Casa", "house", .arcilla, "hogar"),
            ("Viajes", "airplane", .niebla, "vacaciones"),
            ("Salud", "heart", .rosa, "médico"),
            ("Deporte", "figure.run", .salvia, "entreno ejercicio"),
            ("Recetas", "fork.knife", .arena, "cocina comida"),
            ("Libros", "book.closed", .malva, "lectura"),
            ("Estudios", "graduationcap", .grafito, "universidad cursos clase"),
            ("Mascotas", "pawprint", .lino, "perro gato animales"),
        ]),
        group("Organización", [
            ("Importante", "star", .arena, "favorito"),
            ("En curso", "clock", .niebla, "pendiente"),
            ("Terminado", "checkmark", .salvia, "hecho listo"),
            ("Archivo", "archivebox", .lino, "antiguo guardado"),
            ("Privado", "lock", .grafito, "seguridad"),
            ("Descargas", "arrow.down", .niebla, "bajar"),
            ("Copias", "externaldrive", .malva, "backup seguridad"),
            ("Compartido", "square.and.arrow.up", .rosa, "enviar"),
        ]),
        PresetGroup(name: "Solo color", presets: Tint.palette.dropFirst().map { tint, name in
            Preset(id: "color-\(name)", name: name, style: IconStyle(tint: tint), keywords: "color lisa")
        }),
    ]

    private static func group(_ name: String, _ items: [(String, String, Tint, String)]) -> PresetGroup {
        PresetGroup(name: name, presets: items.map { title, symbol, tint, keywords in
            Preset(id: "\(name)-\(title)", name: title, style: IconStyle(tint: tint, glyph: .symbol(symbol)), keywords: keywords)
        })
    }
}

nonisolated struct SymbolItem: Identifiable, Hashable, Sendable {
    let symbol: String
    let name: String
    var id: String { symbol }
}

nonisolated struct SymbolGroup: Identifiable, Sendable {
    let name: String
    let items: [SymbolItem]
    var id: String { name }
}

nonisolated enum SymbolLibrary {
    static let groups: [SymbolGroup] = [
        group("Tecnología", [
            ("chevron.left.forwardslash.chevron.right", "Código"), ("curlybraces", "Llaves"), ("apple.terminal", "Terminal"),
            ("swift", "Swift"), ("globe", "Web"), ("network", "Red"), ("server.rack", "Servidor"),
            ("cylinder.split.1x2", "Base de datos"), ("cpu", "Procesador"), ("memorychip", "Memoria"), ("iphone", "Móvil"),
            ("laptopcomputer", "Portátil"), ("desktopcomputer", "Ordenador"), ("applewatch", "Reloj"), ("gamecontroller", "Juegos"),
            ("ladybug", "Error"), ("testtube.2", "Pruebas"), ("sparkles", "IA"), ("brain", "Cerebro"),
            ("wifi", "Wifi"), ("cloud", "Nube"), ("externaldrive", "Disco"), ("qrcode", "Código QR"), ("gearshape", "Ajustes"),
        ]),
        group("Objetos", [
            ("hammer", "Martillo"), ("wrench.and.screwdriver", "Herramientas"), ("shippingbox", "Paquete"), ("archivebox", "Archivador"),
            ("tray.full", "Bandeja"), ("briefcase", "Maletín"), ("bag", "Bolsa"), ("cart", "Compra"),
            ("creditcard", "Tarjeta"), ("eurosign", "Euro"), ("key", "Llave"), ("lock", "Candado"),
            ("lightbulb", "Bombilla"), ("bell", "Campana"), ("tag", "Etiqueta"), ("bookmark", "Marcador"),
            ("paperclip", "Clip"), ("pin", "Chincheta"), ("scissors", "Tijeras"), ("gift", "Regalo"),
            ("trophy", "Trofeo"), ("umbrella", "Paraguas"), ("cup.and.saucer", "Café"), ("fork.knife", "Cubiertos"),
        ]),
        group("Documentos", [
            ("doc", "Documento"), ("doc.text", "Texto"), ("doc.on.doc", "Copias"), ("note.text", "Nota"),
            ("book.closed", "Libro"), ("books.vertical", "Biblioteca"), ("newspaper", "Periódico"), ("list.bullet", "Lista"),
            ("checklist", "Tareas"), ("calendar", "Calendario"), ("chart.bar", "Barras"), ("chart.pie", "Sectores"),
            ("chart.line.uptrend.xyaxis", "Evolución"), ("tablecells", "Tabla"), ("signature", "Firma"), ("envelope", "Correo"),
        ]),
        group("Creatividad", [
            ("paintbrush.pointed", "Pincel"), ("paintpalette", "Paleta"), ("pencil", "Lápiz"), ("ruler", "Regla"),
            ("textformat", "Tipografía"), ("photo", "Imagen"), ("camera", "Cámara"), ("film", "Película"),
            ("video", "Vídeo"), ("music.note", "Nota musical"), ("headphones", "Auriculares"), ("microphone", "Micrófono"),
            ("waveform", "Onda"), ("theatermasks", "Teatro"), ("cube", "Cubo"), ("square.stack.3d.up", "Capas"),
        ]),
        group("Personas y lugares", [
            ("person", "Persona"), ("person.2", "Dos personas"), ("person.3", "Grupo"), ("bubble.left", "Mensaje"),
            ("phone", "Teléfono"), ("house", "Casa"), ("building.2", "Edificios"), ("graduationcap", "Birrete"),
            ("cross.case", "Botiquín"), ("map", "Mapa"), ("mappin", "Ubicación"), ("airplane", "Avión"),
            ("car", "Coche"), ("bicycle", "Bicicleta"), ("figure.run", "Correr"), ("dumbbell", "Pesas"),
        ]),
        group("Naturaleza", [
            ("leaf", "Hoja"), ("tree", "Árbol"), ("camera.macro", "Flor"), ("pawprint", "Huella"),
            ("dog", "Perro"), ("cat", "Gato"), ("bird", "Pájaro"), ("fish", "Pez"),
            ("sun.max", "Sol"), ("moon", "Luna"), ("flame", "Fuego"), ("drop", "Gota"),
            ("snowflake", "Nieve"), ("bolt", "Rayo"), ("mountain.2", "Montañas"), ("globe.europe.africa", "Tierra"),
        ]),
        group("Señales", [
            ("star", "Estrella"), ("heart", "Corazón"), ("flag", "Bandera"), ("checkmark", "Hecho"),
            ("xmark", "Cruz"), ("exclamationmark", "Atención"), ("questionmark", "Pregunta"), ("plus", "Más"),
            ("arrow.down", "Descarga"), ("arrow.up", "Subida"), ("arrow.triangle.2.circlepath", "Sincronizar"), ("link", "Enlace"),
            ("square.and.arrow.up", "Compartir"), ("clock", "Reloj de pared"), ("eye", "Ojo"), ("infinity", "Infinito"),
        ]),
    ]

    static func matching(_ query: String) -> [SymbolItem] {
        var found = groups.flatMap(\.items).filter {
            $0.name.localizedStandardContains(query) || $0.symbol.localizedStandardContains(query)
        }
        // Cualquier SF Symbol sirve si se escribe su nombre exacto.
        let exact = query.lowercased()
        if !found.contains(where: { $0.symbol == exact }), NSImage(systemSymbolName: exact, accessibilityDescription: nil) != nil {
            found.insert(SymbolItem(symbol: exact, name: exact), at: 0)
        }
        return found
    }

    private static func group(_ name: String, _ items: [(String, String)]) -> SymbolGroup {
        SymbolGroup(name: name, items: items.map { SymbolItem(symbol: $0.0, name: $0.1) })
    }
}

nonisolated struct EmojiItem: Identifiable, Sendable {
    let emoji: String
    /// Nombre y, separadas por comas, otras palabras con las que se puede encontrar.
    let words: String
    var id: String { emoji }
    var name: String { words.split(separator: ",").first.map(String.init) ?? emoji }
}

nonisolated enum EmojiLibrary {
    static let items: [EmojiItem] = [
        ("💻", "Portátil, ordenador"), ("📱", "Móvil, teléfono"), ("🖥️", "Ordenador, pantalla"),
        ("⌨️", "Teclado"), ("🧪", "Tubo de ensayo, pruebas, laboratorio"), ("🧩", "Puzle, pieza"),
        ("🤖", "Robot, IA"), ("🚀", "Cohete, lanzamiento"), ("🔧", "Llave inglesa, herramienta"),
        ("⚙️", "Engranaje, ajustes"), ("📦", "Paquete, caja"), ("🔒", "Candado, privado"), ("📁", "Carpeta"),
        ("📚", "Libros, biblioteca"), ("📖", "Libro abierto, lectura"), ("📝", "Nota, escribir"),
        ("📌", "Chincheta"), ("📎", "Clip"), ("📊", "Gráfico, barras"), ("📅", "Calendario, fecha"),
        ("✉️", "Sobre, correo"), ("💼", "Maletín, trabajo"), ("💶", "Euros, dinero"), ("🧾", "Recibo, factura"),
        ("🎨", "Paleta, arte, diseño"), ("✏️", "Lápiz"), ("📷", "Cámara, foto"), ("🎬", "Claqueta, vídeo, cine"),
        ("🎵", "Nota musical, música"), ("🎧", "Auriculares, música"), ("🎮", "Mando, juegos"),
        ("🎲", "Dado, juegos"), ("🏠", "Casa, hogar"), ("🪴", "Maceta, planta"), ("🌿", "Hierba, planta"),
        ("🌸", "Flor, cerezo"), ("🌊", "Ola, mar"), ("🏔️", "Montaña"), ("☀️", "Sol"), ("🌙", "Luna, noche"),
        ("⭐️", "Estrella, favorito"), ("🔥", "Fuego"), ("⚡️", "Rayo, energía"), ("🌈", "Arcoíris, colores"),
        ("✈️", "Avión, viajes"), ("🚗", "Coche"), ("🚲", "Bicicleta"), ("🗺️", "Mapa, viajes"),
        ("🐶", "Perro, mascota"), ("🐱", "Gato, mascota"), ("🐰", "Conejo"), ("🦊", "Zorro"), ("🐻", "Oso"),
        ("🐼", "Panda"), ("🐸", "Rana"), ("🐦", "Pájaro"), ("☕️", "Café"), ("🍎", "Manzana, fruta"),
        ("🍋", "Limón, fruta"), ("🥑", "Aguacate"), ("🍕", "Pizza, comida"), ("🍰", "Tarta, postre"),
        ("⚽️", "Fútbol, balón, deporte"), ("🏀", "Baloncesto, balón, deporte"),
        ("🏋️", "Pesas, gimnasio, deporte"), ("🧘", "Yoga, meditación"), ("❤️", "Corazón, amor"),
        ("💡", "Bombilla, idea"), ("🎁", "Regalo"), ("🎓", "Birrete, estudios"), ("🏆", "Trofeo, premio"),
        ("✅", "Hecho, completado"),
    ].map { EmojiItem(emoji: $0.0, words: $0.1) }

    static func matching(_ query: String) -> [EmojiItem] {
        items.filter { $0.words.localizedStandardContains(query) || $0.emoji == query }
    }
}
