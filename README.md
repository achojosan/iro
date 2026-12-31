<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/portada-oscuro.webp">
  <img src=".github/portada-claro.webp" alt="Iro: ponle color a tus carpetas" width="100%">
</picture>

<br>
<br>

[![Descargas](https://img.shields.io/github/downloads/achojosan/iro/total?style=flat-square&label=Descargas&color=3F4F74)](https://github.com/achojosan/iro/releases) ![macOS 27](https://img.shields.io/badge/macOS-27-3F4F74?style=flat-square&logo=apple&logoColor=white) ![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-3F4F74?style=flat-square) ![Swift 6](https://img.shields.io/badge/Swift-6-C08A6E?style=flat-square&logo=swift&logoColor=white) ![SwiftUI](https://img.shields.io/badge/SwiftUI-nativa-C08A6E?style=flat-square)

**[Descargar](https://github.com/achojosan/iro/releases/latest/download/Iro.dmg)** · [Web](https://iro.achojosan.com) · [Qué hace](#qué-hace) · [Instalar](#instalar) · [Compilar](#compilar) · [Cómo funciona](app/README.md)

</div>

Las carpetas del Finder son todas azules e iguales. Iro les pone un color y un símbolo para que encuentres la que buscas sin
leer su nombre. Es una app nativa, funciona sin conexión y no depende de nada externo.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/ventana-oscuro.webp">
  <img src=".github/ventana-claro.webp" alt="Ventana de Iro: a la izquierda, la carpeta con su color; a la derecha, los iconos listos para usar" width="100%">
</picture>

## Qué hace

- **52 iconos listos**, con su color y su símbolo, ordenados por temas. También puedes guardar los tuyos.
- **El logo y los colores de tu proyecto.** Eliges la carpeta de una app o una web y Iro busca en ella el icono, el favicon, el
  logo y los colores del código, y te propone carpetas ya hechas.
- **Símbolos, emoji o tu propia imagen**, sobre ocho colores o el que tú elijas.
- **Nítido en cualquier tamaño.** Cada icono se dibuja siete veces, de 16 a 1024 píxeles, con el trazo más grueso en los pequeños.
- **Varias carpetas a la vez**, y siempre con vuelta atrás: deshacer o restaurar el icono original.
- **Privado.** Los archivos de tus proyectos solo los lee, y nada sale de tu Mac.

| Atajo | Acción |
| :-- | :-- |
| <kbd>⌘</kbd> <kbd>O</kbd> | Elegir carpeta |
| <kbd>⌘</kbd> <kbd>↩</kbd> | Aplicar el icono |
| <kbd>⌘</kbd> <kbd>⌫</kbd> | Restaurar el icono original |
| <kbd>⌘</kbd> <kbd>Z</kbd> | Deshacer |
| <kbd>⌘</kbd> <kbd>S</kbd> | Guardar en «Tuyos» |
| <kbd>⌘</kbd> <kbd>F</kbd> | Buscar |

## Instalar

Necesitas macOS 27 y un Mac con Apple Silicon.

1. [Descarga Iro](https://github.com/achojosan/iro/releases/latest/download/Iro.dmg), abre el archivo y arrastra la app a Aplicaciones.
2. Ábrela. La primera vez, macOS la bloqueará.
3. Ve a **Ajustes del Sistema › Privacidad y seguridad** y pulsa **Abrir igualmente**.

El bloqueo aparece porque Iro aún no está verificada por Apple. Si lo prefieres, puedes revisar el código y compilarla tú.

## Compilar

Hacen falta Xcode, con el SDK de macOS 27, y [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
git clone https://github.com/achojosan/iro.git
cd iro/app
xcodegen generate
xcodebuild -project Iro.xcodeproj -scheme Iro -configuration Release -derivedDataPath build build
open build/Build/Products/Release/Iro.app
```

El [README de la app](app/README.md) explica cómo está hecha y cómo crear el instalador.

## El nombre

いろ se lee *iro* y significa «color» en japonés. El símbolo es い, su primera letra: el trazo grande recoge y el pequeño pone el color.

## Licencia

Iro es de código abierto, con licencia [MIT](LICENSE). Los símbolos y la carpeta del sistema son de Apple.

---

<div align="center">

Hecha por [achojosan](https://achojosan.com)

</div>
