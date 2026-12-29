import ActivityKit
import SwiftUI
import WidgetKit

@main
struct IsloteWidgets: WidgetBundle {
    var body: some Widget { IsloteWidget() }
}

struct IsloteWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MascotaActividad.self) { contexto in
            Grande(estado: contexto.state)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { contexto in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { Grande(estado: contexto.state) }
            } compactLeading: {
                Lado(estado: contexto.state, lugar: .izquierda)
            } compactTrailing: {
                Lado(estado: contexto.state, lugar: .derecha)
            } minimal: {
                // Otra app está usando la isla. iOS no avisa ni deja retirarse, pero pide este formato:
                // vacío, la mascota se esconde, y vuelve sola cuando la isla queda libre.
                EmptyView()
            }
            // Pegada a la cámara por los dos lados, para que parezca que pasa por detrás.
            .contentMargins(.trailing, 0, for: .compactLeading)
            .contentMargins(.leading, 0, for: .compactTrailing)
        }
    }
}

/// Un lado de la isla cerrada. Si la mascota no pasa por él se queda vacío, y iOS lo encoge.
struct Lado: View {
    let estado: MascotaActividad.ContentState
    let lugar: Lugar

    var body: some View {
        let dibujo = estado.dibujo.tamaño(altoMaximo: 24).width
        if !Escena.de(estado.movimiento, ritmo: estado.ritmo, en: lugar).visibles(en: lugar, ancho: Lugar.anchoDeLado, dibujo: dibujo).isEmpty {
            VistaEscena(estado: estado, lugar: lugar, altoMaximo: 24, ancho: Lugar.anchoDeLado)
        }
    }
}

/// La isla abierta (al mantenerla pulsada) y la pantalla de bloqueo.
struct Grande: View {
    let estado: MascotaActividad.ContentState

    var body: some View {
        GeometryReader { g in
            VistaEscena(estado: estado, lugar: .grande, altoMaximo: 64, ancho: g.size.width)
        }
        .frame(height: 64)
    }
}
