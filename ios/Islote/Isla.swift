import ActivityKit
import AppIntents
import Foundation

/// Pone y quita la mascota de la isla.
enum Isla {
    enum Fallo: LocalizedError {
        case desactivada, sinElegir
        var errorDescription: String? {
            switch self {
            case .desactivada: "Las actividades en directo están apagadas. Actívalas en Ajustes > Apps > Islote."
            case .sinElegir: "Abre Islote y elige una mascota primero."
            }
        }
    }

    static var activa: Bool { Activity<MascotaActividad>.activities.contains { $0.activityState == .active } }

    static func soltar(_ dibujo: Dibujo, _ movimiento: Movimiento, ritmo: Int) async throws {
        try await soltar(.init(dibujo: dibujo, movimiento: movimiento, ritmo: ritmo, inicio: .now))
    }

    /// Vuelve a soltar la última. Sirve para renovar las 8 horas desde Atajos.
    static func repetir() async throws {
        guard let datos = UserDefaults.standard.data(forKey: "ultima"),
              var estado = try? JSONDecoder().decode(MascotaActividad.ContentState.self, from: datos) else { throw Fallo.sinElegir }
        estado.inicio = .now
        try await soltar(estado)
    }

    private static func soltar(_ estado: MascotaActividad.ContentState) async throws {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { throw Fallo.desactivada }
        await recoger()
        _ = try Activity.request(attributes: MascotaActividad(), content: .init(state: estado, staleDate: nil))
        UserDefaults.standard.set(try? JSONEncoder().encode(estado), forKey: "ultima")
    }

    static func recoger() async {
        for a in Activity<MascotaActividad>.activities { await a.end(nil, dismissalPolicy: .immediate) }
    }
}

struct SoltarMascota: LiveActivityIntent {
    static let title: LocalizedStringResource = "Soltar mascota en la isla"
    static let description = IntentDescription("Vuelve a poner en la isla la última mascota que elegiste.")

    func perform() async throws -> some IntentResult {
        try await Isla.repetir()
        return .result()
    }
}

struct RecogerMascota: LiveActivityIntent {
    static let title: LocalizedStringResource = "Recoger mascota de la isla"
    static let description = IntentDescription("Quita la mascota de la isla. Útil en una automatización, por ejemplo al abrir la app de música.")

    func perform() async throws -> some IntentResult {
        await Isla.recoger()
        return .result()
    }
}

struct AtajosDeIslote: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: SoltarMascota(), phrases: ["Suelta mi mascota con \(.applicationName)"],
                    shortTitle: "Soltar mascota", systemImageName: "pawprint.fill")
        AppShortcut(intent: RecogerMascota(), phrases: ["Recoge mi mascota con \(.applicationName)"],
                    shortTitle: "Recoger mascota", systemImageName: "moon.zzz.fill")
    }
}
