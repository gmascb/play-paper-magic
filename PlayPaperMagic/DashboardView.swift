import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: AppStore
    @State private var confirmClear = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Vitórias contam o par jogador + comandante.")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.62))

                if store.deckStats.isEmpty {
                    Text("Nenhuma partida encerrada ainda.")
                        .foregroundColor(.white)
                } else {
                    ForEach(store.deckStats) { stat in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(stat.name)
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundColor(.white)
                                Text(stat.commander)
                                    .font(.system(size: 14))
                                    .foregroundColor(.white.opacity(0.62))
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(stat.wins)")
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundColor(Theme.amber)
                                Text(stat.wins == 1 ? "vitória" : "vitórias")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.55))
                                Text("\(stat.games) jogos")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.4))
                            }
                        }
                        .padding(16)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.card))
                    }
                }

                if !store.history.isEmpty {
                    Text("Últimas partidas")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.top, 8)
                    ForEach(Array(store.history.prefix(20))) { match in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(match.winnerName.map { "\($0) venceu" } ?? "Empate")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                            if let commander = match.winnerCommander, match.winnerName != nil {
                                Text(commander)
                                    .font(.system(size: 14))
                                    .foregroundColor(.white.opacity(0.62))
                            }
                            Text(AppDate.formatter.string(from: match.date))
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.4))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
                    }
                    Button("Apagar histórico") { confirmClear = true }
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Color(hex: "#E07A72"))
                        .padding(.top, 8)
                }
            }
            .padding(24)
        }
        .screenBackground()
        .navigationBarTitle("Resultados", displayMode: .inline)
        .alert(isPresented: $confirmClear) {
            Alert(
                title: Text("Apagar o histórico?"),
                message: Text("As vitórias salvas neste iPad somem."),
                primaryButton: .destructive(Text("Apagar")) { store.clearHistory() },
                secondaryButton: .cancel(Text("Cancelar"))
            )
        }
    }
}
