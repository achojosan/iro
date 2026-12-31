#!/bin/zsh
# Compila Iro y crea el instalador en dist/. La primera vez, macOS pide permiso para controlar el Finder.
set -euo pipefail
cd "${0:A:h}/.."

work=$(mktemp -d)
volume=/Volumes/Iro
[[ -e $volume ]] && { echo "Ya hay un disco montado en $volume. Expúlsalo y repite."; exit 1; }
trap '[[ -e $volume ]] && hdiutil detach "$volume" -quiet; rm -rf "$work"' EXIT

xcodegen generate --quiet
xcodebuild -project Iro.xcodeproj -scheme Iro -configuration Release -derivedDataPath build \
    -destination 'platform=macOS' -quiet build
app=build/Build/Products/Release/Iro.app
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")

# Fondo normal y Retina en un solo archivo.
xcrun swiftc -swift-version 6 -default-isolation MainActor -target arm64-apple-macosx27.0 -o "$work/fondo" \
    App/Modelo/IconStyle.swift App/Modelo/PresetLibrary.swift App/Icono/FolderIconRenderer.swift herramientas/fondo/main.swift
"$work/fondo" "$work/fondo.png" 1
"$work/fondo" "$work/fondo@2x.png" 2
tiffutil -cathidpicheck "$work/fondo.png" "$work/fondo@2x.png" -out "$work/fondo.tiff" 2>/dev/null

hdiutil create -size 40m -fs HFS+ -volname Iro -quiet "$work/iro.dmg"
hdiutil attach "$work/iro.dmg" -readwrite -noverify -noautoopen -quiet
ditto "$app" "$volume/Iro.app"
ln -s /Applications "$volume/Aplicaciones"
mkdir "$volume/.background"
cp "$work/fondo.tiff" "$volume/.background/"

# El alto incluye los 28 puntos de la barra de título.
osascript <<'S'
tell application "Finder"
    tell disk "Iro"
        open
        set w to container window
        set current view of w to icon view
        set toolbar visible of w to false
        set statusbar visible of w to false
        set pathbar visible of w to false
        set bounds of w to {300, 160, 1060, 708}
        set o to icon view options of w
        set arrangement of o to not arranged
        set icon size of o to 120
        set text size of o to 13
        set background picture of o to file ".background:fondo.tiff"
        set position of item "Iro.app" to {228, 196}
        set position of item "Aplicaciones" to {532, 196}
        update without registering applications
        delay 1
        close
    end tell
end tell
S

for _ in {1..20}; do [[ -s $volume/.DS_Store ]] && break; sleep 0.5; done
# El icono del disco va al final: el Finder lo quita si ya está al preparar la ventana.
cp "$app/Contents/Resources/AppIcon.icns" "$volume/.VolumeIcon.icns"
xcrun SetFile -a C "$volume"
rm -rf "$volume/.fseventsd" "$volume/.Trashes"
sync
hdiutil detach "$volume" -quiet || { sleep 2; hdiutil detach "$volume" -quiet; }

mkdir -p dist
hdiutil convert "$work/iro.dmg" -format ULFO -ov -quiet -o "dist/Iro-$version.dmg"
hdiutil verify -quiet "dist/Iro-$version.dmg"
echo "dist/Iro-$version.dmg"
