import AudioToolbox

/// Suena al aplicar un icono. Es un sonido de interfaz: usa el volumen de los avisos
/// y calla si en Ajustes del Sistema están desactivados los efectos de sonido.
enum AppliedSound {
    private static let id: SystemSoundID? = {
        guard let url = Bundle.main.url(forResource: "aplicado", withExtension: "wav") else { return nil }
        var id: SystemSoundID = 0
        return AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError ? id : nil
    }()

    static func play() {
        if let id { AudioServicesPlaySystemSound(id) }
    }
}
