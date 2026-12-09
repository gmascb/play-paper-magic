import SwiftUI

struct PlayersView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if store.players.isEmpty {
                    Text("Nenhum jogador salvo. Adicione nome e comandante para preencher a mesa mais rápido.")
                        .foregroundColor(.white.opacity(0.62))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(store.players) { player in
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Nome", text: nameBinding(player.id))
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                        TextField("Comandante", text: commanderBinding(player.id))
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                        Button("Remover") { store.deletePlayer(id: player.id) }
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Color(hex: "#E07A72"))
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.card))
                }
                Button(action: { store.addPlayer() }) {
                    Text("Adicionar jogador")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.amber))
                }
            }
            .padding(24)
        }
        .screenBackground()
        .navigationBarTitle("Jogadores", displayMode: .inline)
    }

    private func nameBinding(_ id: UUID) -> Binding<String> {
        Binding(
            get: { store.players.first { $0.id == id }?.name ?? "" },
            set: { store.updatePlayer(id: id, name: $0) }
        )
    }

    private func commanderBinding(_ id: UUID) -> Binding<String> {
        Binding(
            get: { store.players.first { $0.id == id }?.commander ?? "" },
            set: { store.updatePlayer(id: id, commander: $0) }
        )
    }
}
