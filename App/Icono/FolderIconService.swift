import AppKit

/// Lee, pone y quita el icono propio de una carpeta.
///
/// Desde macOS 26 el Finder tiene además su «Personalizar carpeta», que guarda un símbolo o un emoji en un
/// atributo de la carpeta y tapa cualquier otro icono. Al poner uno de Iro, ese atributo se aparta en otro
/// propio; al restaurar, vuelve a su sitio.
enum FolderIconService {
    private static let native = "com.apple.icon.folder#S"
    private static let nativeBackup = "com.josan.iro.personalizacion"

    static func isFolder(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return values?.isDirectory == true && values?.isPackage != true
    }

    /// Un icono propio son dos cosas: el archivo oculto y el bit que le dice al Finder que lo use.
    static func hasCustomIcon(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path + "/Icon\r") && finderInfo(url)[8] & 0x04 != 0
    }

    /// Copia del icono propio, o `nil` si la carpeta usa el del sistema o uno del Finder.
    static func currentIcon(of url: URL) -> NSImage? {
        guard hasCustomIcon(url) else { return nil }
        return FolderIconRenderer.snapshot(of: NSWorkspace.shared.icon(forFile: url.path))
    }

    /// Pone `icon`, o vuelve a lo que hubiera antes de Iro si es `nil`. Devuelve si ha funcionado.
    static func set(_ icon: NSImage?, on url: URL) -> Bool {
        guard isFolder(url) else { return false }
        if let icon {
            guard NSWorkspace.shared.setIcon(icon, forFile: url.path), hasCustomIcon(url) else { return false }
            if let value = attribute(native, of: url) {
                // Sin copia no se quita nada: es una elección de la persona.
                guard setAttribute(nativeBackup, to: value, of: url) else { return false }
                removexattr(url.path, native, 0)
            }
        } else {
            if hasCustomIcon(url) {
                guard NSWorkspace.shared.setIcon(nil, forFile: url.path), !hasCustomIcon(url) else { return false }
            }
            if let value = attribute(nativeBackup, of: url) {
                var info = finderInfo(url)
                info[8] |= 0x04
                guard setAttribute(native, to: value, of: url),
                      setAttribute("com.apple.FinderInfo", to: Data(info), of: url) else { return false }
                removexattr(url.path, nativeBackup, 0)
            }
        }
        NSWorkspace.shared.noteFileSystemChanged(url.path)
        return true
    }

    // MARK: - Atributos

    private static func finderInfo(_ url: URL) -> [UInt8] {
        let info = attribute("com.apple.FinderInfo", of: url).map([UInt8].init) ?? []
        return info.count == 32 ? info : [UInt8](repeating: 0, count: 32)
    }

    private static func attribute(_ name: String, of url: URL) -> Data? {
        let size = getxattr(url.path, name, nil, 0, 0, 0)
        guard size > 0 else { return nil }
        var data = Data(count: size)
        let read = data.withUnsafeMutableBytes { getxattr(url.path, name, $0.baseAddress, size, 0, 0) }
        return read == size ? data : nil
    }

    private static func setAttribute(_ name: String, to data: Data, of url: URL) -> Bool {
        data.withUnsafeBytes { setxattr(url.path, name, $0.baseAddress, data.count, 0, 0) } == 0
    }
}
