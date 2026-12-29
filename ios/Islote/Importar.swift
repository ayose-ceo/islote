import CoreGraphics
import Foundation
import ImageIO

/// Convierte una imagen o un GIF en una mascota de 20x20 píxeles y 15 colores.
enum Importar {
    enum Fallo: LocalizedError {
        case ilegible, vacia
        var errorDescription: String? {
            switch self {
            case .ilegible: "No he podido abrir esa imagen."
            case .vacia: "Esa imagen es transparente entera."
            }
        }
    }

    static let lado = 20
    private struct Color { var r: Int, g: Int, b: Int }

    static func dibujo(de datos: Data, nombre: String) throws -> Dibujo {
        guard let fuente = CGImageSourceCreateWithData(datos as CFData, nil) else { throw Fallo.ilegible }
        let total = CGImageSourceGetCount(fuente), n = min(4, total)
        let opciones = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: 256] as [CFString: Any] as CFDictionary
        let imagenes = (0..<n).compactMap { CGImageSourceCreateThumbnailAtIndex(fuente, $0 * total / n, opciones) }
        guard !imagenes.isEmpty else { throw Fallo.ilegible }

        // Si solo hay un cuadro, se dejan 2 filas libres arriba para que dé saltitos al correr.
        let quieta = imagenes.count == 1
        let alto = quieta ? lado - 2 : lado
        let recorte = try zona(imagenes, proporcion: Double(lado) / Double(alto))
        let lienzos = imagenes.map { reducir($0, recorte: recorte, alto: alto) }
        let paleta = elegirColores(lienzos.flatMap { $0.compactMap { $0 } })
        guard !paleta.isEmpty else { throw Fallo.vacia }
        let cuadros = lienzos.map { $0.map { $0.map { UInt8(masCercano($0, paleta) + 1) } ?? 0 } }

        func subir(_ c: [UInt8], _ filas: Int) -> Data {
            Dibujo.empaquetar(Array(c.dropFirst(filas * lado)) + [UInt8](repeating: 0, count: filas * lado))
        }
        let corre = (0..<4).map { quieta ? subir(cuadros[0], $0 % 2 * 2) : subir(cuadros[$0 % cuadros.count], 0) }
        let reposo = [subir(cuadros[0], 0), subir(cuadros[0], quieta ? 1 : 0)]
        return Dibujo(id: "mia-" + UUID().uuidString.prefix(8), nombre: nombre, animal: "Tuya", ancho: lado, alto: lado,
                      paleta: Data(paleta.flatMap { [UInt8($0.r), UInt8($0.g), UInt8($0.b)] }),
                      cuadros: corre + reposo + [reposo[0], reposo[0]])
    }

    private static func pixeles(_ ancho: Int, _ alto: Int, _ calidad: CGInterpolationQuality, _ pintar: (CGContext) -> Void) -> [UInt8] {
        var buf = [UInt8](repeating: 0, count: ancho * alto * 4)
        buf.withUnsafeMutableBytes { p in
            guard let c = CGContext(data: p.baseAddress, width: ancho, height: alto, bitsPerComponent: 8, bytesPerRow: ancho * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            c.interpolationQuality = calidad
            pintar(c)
        }
        return buf
    }

    /// Qué parte de la imagen se usa. Con fondo transparente, lo dibujado; en una foto, el centro.
    private static func zona(_ imagenes: [CGImage], proporcion: Double) throws -> CGRect {
        let w = imagenes[0].width, h = imagenes[0].height
        var x0 = w, y0 = h, x1 = -1, y1 = -1, transparente = false
        for i in imagenes {
            let p = pixeles(w, h, .none) { $0.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h)) }
            for y in 0..<h {
                for x in 0..<w {
                    if p[(y * w + x) * 4 + 3] < 128 { transparente = true; continue }
                    x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
                }
            }
        }
        guard x1 >= 0 else { throw Fallo.vacia }
        let caja = CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
        let cabe = max(caja.width / proporcion, caja.height), llena = min(caja.width / proporcion, caja.height)
        let altoZona = transparente ? cabe : llena
        let tam = CGSize(width: altoZona * proporcion, height: altoZona)
        // Con transparencia, los pies se apoyan en el suelo; en una foto se centra.
        return CGRect(x: caja.midX - tam.width / 2, y: transparente ? caja.maxY - tam.height : caja.midY - tam.height / 2,
                      width: tam.width, height: tam.height)
    }

    private static func reducir(_ imagen: CGImage, recorte: CGRect, alto: Int) -> [Color?] {
        let escala = Double(alto) / recorte.height
        let ampliar = escala >= 1
        let p = pixeles(lado, lado, ampliar ? .none : .high) { c in
            // Core Graphics cuenta desde abajo.
            let y = (recorte.maxY - Double(imagen.height)) * escala
            c.clip(to: CGRect(x: 0, y: 0, width: lado, height: alto))
            c.draw(imagen, in: CGRect(x: -recorte.minX * escala, y: y, width: Double(imagen.width) * escala,
                                      height: Double(imagen.height) * escala))
        }
        return (0..<(lado * lado)).map { i in
            let a = Int(p[i * 4 + 3])
            guard a >= 128 else { return nil }
            func canal(_ k: Int) -> Int { min(255, Int(p[i * 4 + k]) * 255 / a) }
            return Color(r: canal(0), g: canal(1), b: canal(2))
        }
    }

    /// Reparte los colores en 15 grupos, cortando siempre por el que más varía.
    private static func elegirColores(_ colores: [Color]) -> [Color] {
        guard !colores.isEmpty else { return [] }
        let canales: [KeyPath<Color, Int>] = [\.r, \.g, \.b]
        func variacion(_ g: [Color], _ k: KeyPath<Color, Int>) -> Int {
            let v = g.map { $0[keyPath: k] }
            return v.max()! - v.min()!
        }
        var grupos = [colores]
        while grupos.count < 15 {
            let mejor = grupos.indices.flatMap { i in canales.map { (i, $0, variacion(grupos[i], $0)) } }.max { $0.2 < $1.2 }!
            guard mejor.2 > 8 else { break }
            let orden = grupos[mejor.0].sorted { $0[keyPath: mejor.1] < $1[keyPath: mejor.1] }
            // Se corta por la mitad del intervalo, no de la lista: así no se pierden ojos ni bigotes.
            let medio = (orden.first![keyPath: mejor.1] + orden.last![keyPath: mejor.1]) / 2
            grupos[mejor.0] = orden.filter { $0[keyPath: mejor.1] <= medio }
            grupos.append(orden.filter { $0[keyPath: mejor.1] > medio })
        }
        return grupos.map { g in
            Color(r: g.map(\.r).reduce(0, +) / g.count, g: g.map(\.g).reduce(0, +) / g.count, b: g.map(\.b).reduce(0, +) / g.count)
        }
    }

    private static func masCercano(_ c: Color, _ paleta: [Color]) -> Int {
        func distancia(_ p: Color) -> Int { (c.r - p.r) * (c.r - p.r) + (c.g - p.g) * (c.g - p.g) + (c.b - p.b) * (c.b - p.b) }
        return paleta.indices.min { distancia(paleta[$0]) < distancia(paleta[$1]) }!
    }
}
