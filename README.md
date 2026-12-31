# Iro

App nativa de macOS para poner iconos a las carpetas. SwiftUI, macOS 27, sin dependencias ni conexión.

El símbolo es い, la primera letra de いろ (*iro*, «color») y del *iroha*, el poema que durante siglos fue el orden
alfabético japonés. El trazo grande recoge; el pequeño pone el color.

- **Listos:** 52 iconos con su color y su símbolo, por temas. Los que guardes aparecen en «Tuyos» y se ordenan arrastrando.
- **Del proyecto:** al elegir una carpeta, busca en ella logotipos (`.icon`, `AppIcon`, `.icns`, favicon, `logo.svg`…) y colores
  (`AccentColor`, variables CSS, `theme-color`, `colors.xml`…) y propone iconos hechos con ellos. Solo lee.
- **Símbolos, emoji o tu propia imagen**, que se puede grabar en la carpeta si tiene fondo transparente.
- **Color propio:** el último hueco de los colores abre un mezclador con cuentagotas y código. Se recuerda el último.
- **Varias carpetas a la vez**, deshacer (⌘Z) y restaurar el icono original (⌘⌫).

- **Un sonido breve** al aplicar. Usa el volumen de los avisos y calla si los efectos de sonido del sistema están desactivados.

## Instalar

Abre `Iro-<versión>.dmg` y arrastra Iro a Aplicaciones. Necesita macOS 27 y un Mac con Apple Silicon.

La app aún no está firmada con un certificado Developer ID ni notarizada. Si te descargas el DMG, macOS la bloqueará la primera
vez: hay que permitirla en Ajustes del Sistema › Privacidad y seguridad › «Abrir igualmente».

## Compilar

```bash
xcodegen generate && xcodebuild -project Iro.xcodeproj -scheme Iro -configuration Release -derivedDataPath build build
```

La app queda en `build/Build/Products/Release/Iro.app`. Las pruebas: el mismo comando con `test` y sin `-configuration Release`.

Para crear el instalador en `dist/`:

```bash
herramientas/dmg.sh
```

El fondo lo dibuja `herramientas/fondo/main.swift` con las carpetas que pinta la propia app, y el sonido sale de `herramientas/sonido.py`.

## Cómo funciona

- `App/Icono`: recolorea la carpeta del propio sistema y dibuja cada tamaño por separado. Se aplica con `NSWorkspace.setIcon`,
  que guarda un archivo oculto `Icon\r` dentro de la carpeta. En un repositorio aparece como archivo sin seguimiento.
- `App/Proyecto`: lectura de logotipos y colores.
- `App/Vistas`: la interfaz. `StageView` es la carpeta y sus acciones, `PigmentRail` los colores, `ColorMixer` el color propio y `TrayView` la galería.
  El movimiento está en `Motion.swift` y el teñido en `Dye.swift`.
- `LaunchView`: el arranque. Los trazos del símbolo están en `BrandStroke`; si cambian, hay que rehacer también los SVG
  de `AppIcon.icon`.
- Tus presets se guardan en `~/Library/Application Support/Iro/presets.json`.
- En `TrayView`, no meter las rejillas en un `LazyVStack`: SwiftUI se cierra al cambiar de pestaña (macOS 27.2).
