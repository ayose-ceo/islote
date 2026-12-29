import PhotosUI
import SwiftUI

struct Inicio: View {
    @Bindable var catalogo: Catalogo
    @AppStorage("elegida") private var elegida = "miga"
    @AppStorage("movimiento") private var movimiento = Movimiento.corretea
    @AppStorage("ritmo") private var ritmo = 6
    @State private var enLaIsla = false
    @State private var foto: PhotosPickerItem?
    @State private var fallo: String?
    @State private var ajustes = false
    @Environment(\.scenePhase) private var fase

    private var mascota: Dibujo? { catalogo.todas.first { $0.id == elegida } ?? catalogo.todas.first }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    if let mascota { IslaDePrueba(dibujo: mascota, movimiento: movimiento, ritmo: ritmo) }
                    mascotas
                    VStack(spacing: 14) {
                        Picker("Movimiento", selection: $movimiento) {
                            ForEach(Movimiento.allCases) { Text($0.titulo).tag($0) }
                        }
                        Picker("Velocidad", selection: $ritmo) {
                            Text("Tranquila").tag(4)
                            Text("Normal").tag(6)
                            Text("Rápida").tag(8)
                        }
                        .disabled(movimiento == .descansa)
                    }
                    .pickerStyle(.segmented)
                }
                .padding(20)
            }
            .navigationTitle("Islote")
            .toolbar {
                Button("Servidor", systemImage: "server.rack") { ajustes = true }
            }
            .safeAreaInset(edge: .bottom) { botones }
            .sheet(isPresented: $ajustes) { AjustesServidor(catalogo: catalogo) }
            .alert("No ha salido bien", isPresented: .init(get: { fallo != nil }, set: { if !$0 { fallo = nil } })) {
            } message: { Text(fallo ?? "") }
        }
        .onChange(of: foto) { _, nueva in
            guard let nueva else { return }
            foto = nil
            Task { await subir(nueva) }
        }
        .onChange(of: fase, initial: true) { _, f in if f == .active { enLaIsla = Isla.activa } }
        .task { await catalogo.actualizar() }
    }

    private var mascotas: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 12) {
            ForEach(catalogo.todas) { d in
                Button { elegida = d.id } label: { Ficha(dibujo: d, elegida: d.id == mascota?.id) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        if catalogo.esMia(d) {
                            Button("Borrar", systemImage: "trash", role: .destructive) { catalogo.borrar(d) }
                        }
                    }
            }
            PhotosPicker(selection: $foto, matching: .images) {
                VStack(spacing: 8) {
                    Image(systemName: "plus").font(.title2).frame(height: 48)
                    Text("Subir").font(.subheadline.weight(.semibold))
                    Text("Foto o GIF").font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.tertiary, style: .init(lineWidth: 1.5, dash: [5])))
            }
            .buttonStyle(.plain)
        }
    }

    private var botones: some View {
        VStack(spacing: 8) {
            if enLaIsla {
                Text("Ya está en la isla. Sal a la pantalla de inicio para verla.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            HStack(spacing: 12) {
                if enLaIsla {
                    Button { Task { await Isla.recoger(); enLaIsla = false } } label: { Text("Recoger").frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered)
                }
                Button { Task { await soltar() } } label: {
                    Text(enLaIsla ? "Cambiar" : "Soltar en la isla").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(mascota == nil)
            }
            .controlSize(.large)
            .fontWeight(.semibold)
        }
        .padding(16)
        .background(.bar)
    }

    private func soltar() async {
        guard let mascota else { return }
        do {
            try await Isla.soltar(mascota, movimiento, ritmo: ritmo)
        } catch {
            fallo = error.localizedDescription
        }
        enLaIsla = Isla.activa
    }

    private func subir(_ item: PhotosPickerItem) async {
        do {
            guard let datos = try await item.loadTransferable(type: Data.self) else { throw Importar.Fallo.ilegible }
            let nombre = "Mía \(catalogo.mias.count + 1)"
            let nueva = try await Task.detached { try Importar.dibujo(de: datos, nombre: nombre) }.value
            catalogo.añadir(nueva)
            elegida = nueva.id
        } catch {
            fallo = error.localizedDescription
        }
    }
}

private struct Ficha: View {
    let dibujo: Dibujo
    let elegida: Bool

    var body: some View {
        VStack(spacing: 8) {
            Cuadro(dibujo: dibujo, cuadro: "quieto0", alto: 48)
            Text(dibujo.nombre).font(.subheadline.weight(.semibold))
            Text(dibujo.animal).font(.caption).foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.quaternary.opacity(elegida ? 1 : 0.5), in: RoundedRectangle(cornerRadius: 18))
        .overlay { if elegida { RoundedRectangle(cornerRadius: 18).strokeBorder(.tint, lineWidth: 2) } }
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(elegida ? .isSelected : [])
    }
}

private struct Cuadro: View {
    let dibujo: Dibujo
    let cuadro: String
    let alto: CGFloat

    var body: some View {
        let t = dibujo.tamaño(altoMaximo: alto)
        if let imagen = dibujo.imagen(cuadro) {
            Image(decorative: imagen, scale: 1).interpolation(.none).resizable().frame(width: t.width, height: t.height)
                .frame(height: alto)
        }
    }
}

/// Una isla dibujada, para ver cómo queda antes de soltar la mascota. Aquí sí se puede animar sin trucos.
private struct IslaDePrueba: View {
    let dibujo: Dibujo
    let movimiento: Movimiento
    let ritmo: Int

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1 / Double(ritmo * 2))) { reloj in
            let t = reloj.date.timeIntervalSinceReferenceDate
            HStack(spacing: 0) {
                lado(.izquierda, t)
                Spacer(minLength: 0)
                lado(.derecha, t)
            }
            .padding(.horizontal, 8)
            .frame(width: 230, height: 37)
            .background(.black, in: Capsule())
            .padding(.vertical, 26)
            .frame(maxWidth: .infinity)
            .background(LinearGradient(colors: [.indigo, .purple.opacity(0.7)], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 24))
        }
        .accessibilityHidden(true)
    }

    private func lado(_ lugar: Lugar, _ t: TimeInterval) -> some View {
        let v = Escena.de(movimiento, ritmo: ritmo, en: lugar).ventana(en: t)
        let ancho = Lugar.anchoDeLado
        return ZStack(alignment: .leading) {
            if let v {
                Cuadro(dibujo: dibujo, cuadro: v.c, alto: 24)
                    .scaleEffect(x: v.v ? -1 : 1)
                    .offset(x: lugar.posicion(v.x, ancho: ancho, dibujo: dibujo.tamaño(altoMaximo: 24).width))
            }
        }
        .frame(width: ancho, height: 24, alignment: .leading)
        .clipped()
    }
}

private struct AjustesServidor: View {
    @Bindable var catalogo: Catalogo
    @Environment(\.dismiss) private var cerrar

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://…", text: $catalogo.servidor)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button("Buscar mascotas nuevas") { Task { await catalogo.actualizar() } }
                        .disabled(catalogo.servidor.isEmpty)
                } footer: {
                    Text(catalogo.avisoServidor ?? "Es opcional. Si pones la dirección de tu servidor, la app trae de ahí las mascotas nuevas sin tener que reinstalarla.")
                }
            }
            .navigationTitle("Servidor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Hecho") { cerrar() } }
        }
        .presentationDetents([.medium])
    }
}
