import Foundation
import Observation

/// Una mascota tal y como viene en mascotas.json, el archivo que crea herramientas/generar.py.
private struct MascotaJSON: Decodable {
    var id: String, nombre: String, animal: String
    var ancho: Int, alto: Int
    var paleta: [String]
    var cuadros: [String: [String]]

    /// Lo que llega del servidor puede estar mal: si algo no cuadra, esa mascota se descarta.
    var dibujo: Dibujo? {
        let orden = [("corre", 4), ("quieto", 2), ("duerme", 2)]
        let filas = orden.flatMap { cuadros[$0.0] ?? [] }
        guard orden.allSatisfy({ cuadros[$0.0]?.count == $0.1 }), !id.isEmpty, id.count <= 40, nombre.count <= 40,
              animal.count <= 40, (1...20).contains(ancho), (1...20).contains(alto), paleta.count <= 15 else { return nil }
        var colores = Data()
        for c in paleta {
            guard c.count == 6, let v = UInt32(c, radix: 16) else { return nil }
            colores.append(contentsOf: [UInt8(v >> 16 & 255), UInt8(v >> 8 & 255), UInt8(v & 255)])
        }
        var empaquetados: [Data] = []
        for f in filas {
            let indices = f.compactMap { $0.hexDigitValue.map(UInt8.init) }
            guard indices.count == ancho * alto, f.count == indices.count else { return nil }
            empaquetados.append(Dibujo.empaquetar(indices))
        }
        return Dibujo(id: id, nombre: nombre, animal: animal, ancho: ancho, alto: alto, paleta: colores, cuadros: empaquetados)
    }
}

@MainActor @Observable
final class Catalogo {
    private(set) var deSerie: [Dibujo] = []
    private(set) var mias: [Dibujo] = []
    private(set) var avisoServidor: String?
    var servidor: String { didSet { UserDefaults.standard.set(servidor, forKey: "servidor") } }

    var todas: [Dibujo] { deSerie + mias }

    private static let carpeta = URL.applicationSupportDirectory
    private static let archivoMias = carpeta.appending(path: "mis-mascotas.json")
    private static let archivoServidor = carpeta.appending(path: "servidor.json")

    init() {
        servidor = UserDefaults.standard.string(forKey: "servidor") ?? ""
        try? FileManager.default.createDirectory(at: Self.carpeta, withIntermediateDirectories: true)
        let incluidas = Bundle.main.url(forResource: "mascotas", withExtension: "json").flatMap { try? Data(contentsOf: $0) }
        deSerie = Self.leer(incluidas)
        if !servidor.isEmpty { mezclar(Self.leer(try? Data(contentsOf: Self.archivoServidor))) }
        if let d = try? Data(contentsOf: Self.archivoMias) { mias = (try? JSONDecoder().decode([Dibujo].self, from: d)) ?? [] }
    }

    private static func leer(_ datos: Data?) -> [Dibujo] {
        guard let datos, let lista = try? JSONDecoder().decode([MascotaJSON].self, from: datos) else { return [] }
        return lista.compactMap(\.dibujo)
    }

    /// Las del servidor sustituyen a las de serie con el mismo id; las nuevas van detrás.
    private func mezclar(_ nuevas: [Dibujo]) {
        for n in nuevas {
            if let i = deSerie.firstIndex(where: { $0.id == n.id }) { deSerie[i] = n } else { deSerie.append(n) }
        }
    }

    /// Trae las mascotas del servidor. Si no contesta, se queda con las que ya tenía.
    func actualizar() async {
        avisoServidor = nil
        let texto = servidor.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !texto.isEmpty else { return }
        guard let base = URL(string: texto), base.scheme == "https" else {
            avisoServidor = "La dirección tiene que empezar por https://"
            return
        }
        let url = base.pathExtension == "json" ? base : base.appending(path: "mascotas.json")
        do {
            let (datos, respuesta) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 10))
            let nuevas = Self.leer(datos)
            guard (respuesta as? HTTPURLResponse)?.statusCode == 200, !nuevas.isEmpty else {
                avisoServidor = "El servidor contesta, pero ahí no hay mascotas."
                return
            }
            mezclar(nuevas)
            try? datos.write(to: Self.archivoServidor, options: .atomic)
            avisoServidor = "Al día: \(nuevas.count) mascotas en el servidor."
        } catch {
            avisoServidor = "No se ha podido conectar. ¿Está Tailscale encendido?"
        }
    }

    func añadir(_ dibujo: Dibujo) { mias.append(dibujo); guardar() }
    func borrar(_ dibujo: Dibujo) { mias.removeAll { $0.id == dibujo.id }; guardar() }
    func esMia(_ dibujo: Dibujo) -> Bool { mias.contains { $0.id == dibujo.id } }

    private func guardar() {
        try? JSONEncoder().encode(mias).write(to: Self.archivoMias, options: .atomic)
    }
}
