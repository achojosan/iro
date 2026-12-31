# La app

App nativa de macOS en SwiftUI, sin dependencias. Qué hace y cómo se instala está en el [README principal](../README.md); aquí,
cómo está hecha.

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

## Publicar una versión

El archivo se sube siempre como `Iro.dmg`: la web y el README enlazan a `releases/latest/download/Iro.dmg`.

```bash
cp dist/Iro-<versión>.dmg /tmp/Iro.dmg && gh release create v<versión> /tmp/Iro.dmg --title "Iro <versión>"
```

## Cómo funciona

- `App/Icono`: recolorea la carpeta del propio sistema y dibuja cada tamaño por separado. Se aplica con `NSWorkspace.setIcon`,
  que guarda un archivo oculto `Icon\r` dentro de la carpeta. En un repositorio aparece como archivo sin seguimiento.
- `App/Proyecto`: lectura de logotipos (`.icon`, `AppIcon`, `.icns`, favicon, `logo.svg`…) y colores (`AccentColor`, variables CSS,
  `theme-color`, `colors.xml`…). Solo lee.
- `App/Modelo/AppliedSound.swift`: el sonido al aplicar. Usa el volumen de los avisos y calla si los efectos de sonido del sistema
  están desactivados.
- `App/Vistas`: la interfaz. `StageView` es la carpeta y sus acciones, `PigmentRail` los colores, `ColorMixer` el color propio y `TrayView` la galería.
  El movimiento está en `Motion.swift` y el teñido en `Dye.swift`.
- `LaunchView`: el arranque. Los trazos del símbolo están en `BrandStroke`; si cambian, hay que rehacer también los SVG
  de `AppIcon.icon`.
- Tus presets se guardan en `~/Library/Application Support/Iro/presets.json`.
- En `TrayView`, no meter las rejillas en un `LazyVStack`: SwiftUI se cierra al cambiar de pestaña (macOS 27.2).
