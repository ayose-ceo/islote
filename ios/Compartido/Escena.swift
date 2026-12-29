import CoreGraphics
import Foundation

enum Movimiento: String, Codable, Hashable, CaseIterable, Identifiable {
    case corretea, sitio, descansa
    var id: String { rawValue }
    var titulo: String {
        switch self {
        case .corretea: "Corretea"
        case .sitio: "En el sitio"
        case .descansa: "Duerme"
        }
    }
}

/// Dónde se dibuja. La isla cerrada son dos trozos, uno a cada lado de la cámara, pero para la mascota es
/// un solo camino. El paso por la cámara es más corto que ella: asoma la cabeza por un lado cuando la cola
/// todavía está en el otro, y así nunca desaparece del todo.
enum Lugar {
    case izquierda, derecha, grande

    static let anchoDeLado: CGFloat = 48
    static let pasoDeCamara: CGFloat = 8

    /// Distancia desde el borde izquierdo de este trozo hasta la mascota.
    func posicion(_ x: Double, ancho: CGFloat, dibujo: CGFloat) -> CGFloat {
        switch self {
        case .grande: x * (ancho - dibujo)
        case .izquierda: x * (2 * ancho + Self.pasoDeCamara - dibujo)
        case .derecha: x * (2 * ancho + Self.pasoDeCamara - dibujo) - ancho - Self.pasoDeCamara
        }
    }
}

/// Lo que hace la mascota: ventanas de tiempo que se repiten cada `periodo` segundos.
/// Los datos salen de escenas.json, que crea herramientas/generar.py.
struct Escena: Codable {
    struct Ventana: Codable {
        var d: Double   // desde
        var h: Double   // hasta (menos de 1 s después)
        var c: String   // cuadro
        var x: Double   // 0 en la punta izquierda, 1 en la derecha
        var v: Bool     // mirando hacia atrás
    }
    var periodo: Int
    var ventanas: [Ventana]

    static let ritmos = [4, 6, 8]

    private static let todas: [String: [String: [String: Escena]]] = {
        guard let url = Bundle.main.url(forResource: "escenas", withExtension: "json"),
              let datos = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: [String: [String: Escena]]].self, from: datos)) ?? [:]
    }()

    static func de(_ movimiento: Movimiento, ritmo: Int, en lugar: Lugar) -> Escena {
        todas[movimiento.rawValue]?[String(ritmo)]?[lugar == .grande ? "grande" : "isla"] ?? Escena(periodo: 2, ventanas: [])
    }

    /// Solo las ventanas en las que la mascota asoma por este trozo: las demás gastarían para nada.
    func visibles(en lugar: Lugar, ancho: CGFloat, dibujo: CGFloat) -> [Ventana] {
        ventanas.filter { v in
            let p = lugar.posicion(v.x, ancho: ancho, dibujo: dibujo)
            return p < ancho && p + dibujo > 0
        }
    }

    func ventana(en t: TimeInterval) -> Ventana? {
        let r = t.truncatingRemainder(dividingBy: Double(periodo))
        return ventanas.first { $0.d <= r && r < $0.h }
    }
}
