import SwiftUI

private enum ResultPrompt: Identifiable {
    case clear
    case row(UUID)

    var id: String {
        switch self {
        case .clear: return "clear"
        case .row(let id): return id.uuidString
        }
    }
}

struct DashboardView: View {
    @EnvironmentObject private var store: AppStore
    @State private var prompt: ResultPrompt?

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
                    HStack {
                        Text("Últimas partidas")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundColor(.white)
                        Spacer()
                        Button("Apagar histórico") { prompt = .clear }
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Color(hex: "#E07A72"))
                            .buttonStyle(PlainButtonStyle())
                    }
                    .padding(.top, 8)
                    ForEach(store.history) { match in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(matchTitle(match))
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(.white)
                                    if match.interrupted != true, let commander = match.winnerCommander, match.winnerName != nil {
                                        Text(commander)
                                            .font(.system(size: 14))
                                            .foregroundColor(.white.opacity(0.62))
                                    }
                                    Text(AppDate.formatter.string(from: match.date))
                                        .font(.system(size: 13))
                                        .foregroundColor(.white.opacity(0.4))
                                }
                                Spacer(minLength: 8)
                                Button("Apagar") { prompt = .row(match.id) }
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Color(hex: "#E07A72"))
                                    .buttonStyle(PlainButtonStyle())
                            }
                            ForEach(Array(match.players.enumerated()), id: \.offset) { _, player in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(player.name)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text(player.commander)
                                        .font(.system(size: 13))
                                        .foregroundColor(.white.opacity(0.55))
                                    if let status = statusLine(player) {
                                        Text(status)
                                            .font(.system(size: 13))
                                            .foregroundColor(.white.opacity(0.78))
                                    } else {
                                        Text("Status não foi salvo nesta partida.")
                                            .font(.system(size: 13))
                                            .foregroundColor(.white.opacity(0.4))
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
                    }
                }
            }
            .padding(24)
            .padding(.bottom, 160)
        }
        .feltBackground()
        .navigationBarTitle("Resultados", displayMode: .inline)
        .alert(item: $prompt) { item in
            switch item {
            case .clear:
                return Alert(
                    title: Text("Apagar o histórico?"),
                    message: Text("As vitórias salvas neste aparelho somem."),
                    primaryButton: .destructive(Text("Apagar")) { store.clearHistory() },
                    secondaryButton: .cancel(Text("Cancelar"))
                )
            case .row(let id):
                let match = store.history.first { $0.id == id }
                let title: String
                if match?.interrupted == true {
                    title = "Apagar este resultado?"
                } else {
                    title = match?.winnerName.map { "Apagar a vitória de \($0)?" } ?? "Apagar este empate?"
                }
                return Alert(
                    title: Text(title),
                    message: Text("Essa linha sai de Resultados. O resto do histórico fica."),
                    primaryButton: .destructive(Text("Apagar")) { store.deleteMatch(id: id) },
                    secondaryButton: .cancel(Text("Cancelar"))
                )
            }
        }
    }

    private func matchTitle(_ match: MatchRecord) -> String {
        if match.interrupted == true { return "Partida reiniciada" }
        return match.winnerName.map { "\($0) venceu" } ?? "Empate"
    }

    private func statusLine(_ player: MatchPlayer) -> String? {
        guard let life = player.life else { return nil }
        var parts = ["\(life) de vida", "veneno \(player.poison ?? 0)", "XP \(player.experience ?? 0)", "rad \(player.rad ?? 0)"]
        if player.eliminated == true {
            let reason = player.eliminationReason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            parts.append(reason.isEmpty ? "fora" : "fora · \(reason)")
        }
        return parts.joined(separator: " · ")
    }
}
