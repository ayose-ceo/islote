import SwiftUI

/// Un obturador hecho con un contador de segundos. La isla no deja animar sin parar, pero sí tiene
/// contadores que el sistema mueve solo. Escritos con nuestras fuentes, su última cifra es un bloque
/// lleno o vacío: se ve durante un segundo desde `desde` y vuelve a verse cada `periodo` segundos.
struct Obturador: View {
    let desde: Date
    let periodo: Int
    let lado: CGFloat

    var body: some View {
        // Un poco más grande que el hueco, para que la cifra de al lado no asome por el borde.
        Text(desde, style: .timer)
            .font(.custom(periodo == 2 ? "IslotePar" : periodo == 5 ? "IsloteCinco" : "IsloteDiez", fixedSize: lado * 1.1))
            .multilineTextAlignment(.trailing)
            .lineLimit(1)
            .fixedSize()
            .frame(width: lado, height: lado, alignment: .trailing)
            .clipped()
    }
}

/// Dibuja una escena en la isla o en la pantalla de bloqueo. Cada cuadro lleva dos obturadores: donde
/// coinciden queda una rendija tan corta como haga falta, y así se pasa de un cuadro por segundo.
struct VistaEscena: View {
    let estado: MascotaActividad.ContentState
    let lugar: Lugar
    let altoMaximo: CGFloat
    let ancho: CGFloat
    @Environment(\.isLuminanceReduced) private var pantallaAtenuada

    var body: some View {
        let escena = Escena.de(estado.movimiento, ritmo: estado.ritmo, en: lugar)
        let tamaño = estado.dibujo.tamaño(altoMaximo: altoMaximo)
        let ventanas = escena.visibles(en: lugar, ancho: ancho, dibujo: tamaño.width)
        ZStack(alignment: .leading) {
            if pantallaAtenuada {
                if lugar != .derecha, let v = ventanas.first { cuadro(v, tamaño) }
            } else {
                ForEach(Array(ventanas.enumerated()), id: \.offset) { _, v in
                    cuadro(v, tamaño, periodo: escena.periodo)
                }
            }
        }
        .frame(width: ancho, height: tamaño.height, alignment: .leading)
        .clipped()
        .accessibilityElement()
        .accessibilityLabel(estado.dibujo.nombre)
    }

    @ViewBuilder
    private func cuadro(_ v: Escena.Ventana, _ tamaño: CGSize, periodo: Int? = nil) -> some View {
        if let imagen = estado.dibujo.imagen(v.c) {
            let lado = max(tamaño.width, tamaño.height)
            // Cada cuadro se cierra un instante después de abrirse el siguiente: si no, a veces hay un hueco
            // negro en el cambio y la mascota parpadea.
            let solape = 0.03
            // Los contadores empiezan 20 s antes para que siempre cuenten hacia delante.
            let base = estado.inicio.addingTimeInterval(-20)
            let dibujo = Image(decorative: imagen, scale: 1)
                .interpolation(.none)
                .resizable()
                .frame(width: tamaño.width, height: tamaño.height)
                .scaleEffect(x: v.v ? -1 : 1)
            Group {
                if let periodo {
                    dibujo
                        .mask { Obturador(desde: base.addingTimeInterval(v.d), periodo: periodo, lado: lado) }
                        .mask { Obturador(desde: base.addingTimeInterval(v.h - 1 + solape), periodo: periodo, lado: lado) }
                } else {
                    dibujo
                }
            }
            .offset(x: lugar.posicion(v.x, ancho: ancho, dibujo: tamaño.width))
        }
    }
}
