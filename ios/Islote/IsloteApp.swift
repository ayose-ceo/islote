import SwiftUI

@main
struct IsloteApp: App {
    @State private var catalogo = Catalogo()

    var body: some Scene {
        WindowGroup {
            Inicio(catalogo: catalogo)
                .preferredColorScheme(.dark)
                .tint(Color(red: 0.96, green: 0.61, blue: 0.27))
        }
    }
}
