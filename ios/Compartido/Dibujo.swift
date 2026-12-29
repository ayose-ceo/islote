import CoreGraphics
import Foundation

/// Una mascota en píxeles, lista para viajar dentro de la actividad (que admite 4 KB como mucho).
/// Son 8 cuadros: 4 corriendo, 2 quieta y 2 durmiendo. Cada píxel ocupa medio byte: 0 es
/// transparente y del 1 al 15 son colores de la paleta.
struct Dibujo: Codable, Hashable, Identifiable {
    var id: String
    var nombre: String
    var animal: String
    var ancho: Int
    var alto: Int
    var paleta: Data
    var cuadros: [Data]

    static let nombresDeCuadros = ["corre0", "corre1", "corre2", "corre3", "quieto0", "quieto1", "duerme0", "duerme1"]

    /// Empaqueta un cuadro que viene con un índice de color por píxel.
    static func empaquetar(_ indices: [UInt8]) -> Data {
        var datos = Data(capacity: (indices.count + 1) / 2)
        for i in stride(from: 0, to: indices.count, by: 2) {
            let segundo = i + 1 < indices.count ? indices[i + 1] : 0
            datos.append(indices[i] << 4 | segundo & 15)
        }
        return datos
    }

    func imagen(_ cuadro: String) -> CGImage? {
        guard let n = Self.nombresDeCuadros.firstIndex(of: cuadro), n < cuadros.count else { return nil }
        let datos = [UInt8](cuadros[n]), colores = [UInt8](paleta)
        guard ancho > 0, alto > 0, datos.count * 2 >= ancho * alto else { return nil }
        var rgba = [UInt8](repeating: 0, count: ancho * alto * 4)
        for i in 0..<(ancho * alto) {
            let indice = Int(i % 2 == 0 ? datos[i / 2] >> 4 : datos[i / 2] & 15)
            guard indice > 0, indice * 3 <= colores.count else { continue }
            for c in 0..<3 { rgba[i * 4 + c] = colores[(indice - 1) * 3 + c] }
            rgba[i * 4 + 3] = 255
        }
        guard let proveedor = CGDataProvider(data: Data(rgba) as CFData) else { return nil }
        return CGImage(width: ancho, height: alto, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: ancho * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: proveedor, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    /// Tamaño en puntos para que cada píxel del dibujo ocupe un número entero de píxeles de la pantalla (3x).
    func tamaño(altoMaximo: CGFloat) -> CGSize {
        let escala = max(1, (altoMaximo * 3 / CGFloat(max(1, alto))).rounded(.down)) / 3
        return CGSize(width: CGFloat(ancho) * escala, height: CGFloat(alto) * escala)
    }
}
