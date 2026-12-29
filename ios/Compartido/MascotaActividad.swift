import ActivityKit
import Foundation

struct MascotaActividad: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var dibujo: Dibujo
        var movimiento: Movimiento
        var ritmo: Int
        /// Reloj común: así, cuando sale por un lado de la cámara, entra por el otro.
        var inicio: Date
    }
}
