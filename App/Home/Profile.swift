import ReplayKit
import SwiftUI

struct Profile: View {
    let studio: Studio?
    @Environment(Portal.self) var portal
    @Environment(\.dismiss) var dismiss
    @AppStorage("mode") var mode = Mode.system
    @AppStorage("accent") var accent = Accent.plum
    @AppStorage("compact") var compact = false
    @AppStorage("haptics") var haptics = true
    @State private var reset = false
    var body: some View {
        NavigationStack {
            Form {
                Section(studio == nil ? "Conectado" : "Demonstração") {
                    HStack {
                        Avatar(name: portal.user?.title ?? "Você")
                        Text(portal.user?.title ?? "Você")
                    }
                    if let name = portal.user?.username { Text("@" + name) }
                }
                Section("Aparência") {
                    Picker("Tema", selection: $mode) {
                        ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.accessibilityIdentifier("tema")
                    Picker("Cor", selection: $accent) {
                        ForEach(Accent.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Toggle("Densidade compacta", isOn: $compact)
                    Toggle("Feedback tátil", isOn: $haptics)
                }
                Section("Compartilhar tela") {
                    NavigationLink("Transmissão pelo iOS") { BroadcastInfo() }
                }
                Section("Sobre") {
                    Text(
                        "Dobra é um cliente independente, sem vínculo com o Discord. A demonstração é local. A conexão permite consultar o perfil e os servidores, guardar links e autorizar avisos."
                    )
                }
                Section {
                    if let studio {
                        Button("Reiniciar demonstração", role: .destructive) { reset = true }
                            .confirmationDialog(
                                "Apagar mensagens, fotos, salvos e rascunhos da demonstração?",
                                isPresented: $reset, titleVisibility: .visible
                            ) {
                                Button("Reiniciar", role: .destructive) {
                                    dismiss()
                                    studio.reset()
                                    Photos.removeAll()
                                }
                                Button("Cancelar", role: .cancel) {}
                            }
                    }
                    Button(studio == nil ? "Desconectar" : "Sair da demonstração") {
                        dismiss()
                        portal.leave()
                    }
                }
            }.navigationTitle("Perfil").toolbar { Button("Fechar") { dismiss() } }
        }
    }
}

struct BroadcastInfo: View {
    var body: some View {
        Form {
            Section {
                Text(
                    "O iOS mostra os provedores de transmissão instalados. Escolha um disponível e confirme no sistema. Para encerrar, use a Central de Controle."
                )
                Text(
                    "O Dobra não impõe limite por região. Cada provedor decide se pode transmitir neste aparelho e local. A conexão com o Discord não autoriza transmitir para um canal."
                )
            }
            Section("Antes de começar") {
                Text(
                    "Notificações e outras informações na tela podem aparecer na transmissão. Ative um Foco e esconda informações pessoais."
                )
                #if targetEnvironment(simulator)
                    Text("Use um aparelho físico com uma extensão de transmissão.")
                #else
                    HStack {
                        Text("Escolher provedor")
                        Spacer()
                        BroadcastPicker().frame(width: 52, height: 52)
                    }
                #endif
            }
        }.navigationTitle("Compartilhar tela").navigationBarTitleDisplayMode(.inline)
    }
}
struct BroadcastPicker: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let view = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 52, height: 52))
        view.showsMicrophoneButton = true
        return view
    }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}
