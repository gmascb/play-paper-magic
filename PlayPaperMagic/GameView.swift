import SwiftUI

struct OptionsRequest: Identifiable {
    var id: UUID
}

struct GameView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var showMesa = false
    @State private var optionsRequest: OptionsRequest?

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                if let game = store.game {
                    let slots = TableLayout.slots(for: game.players.count)
                    ForEach(Array(game.players.enumerated()), id: \.element.id) { index, player in
                        if slots.indices.contains(index) {
                            let slot = slots[index]
                            let rect = TableLayout.frame(for: slot, in: geo.size, gap: 6)
                            PlayerPanelView(
                                playerID: player.id,
                                isActive: game.activeIndex == index && !game.finished,
                                onOptions: { optionsRequest = OptionsRequest(id: player.id) }
                            )
                            .frame(width: rect.width, height: rect.height)
                            .position(x: rect.midX, y: rect.midY)
                        }
                    }

                    if game.finished {
                        resultCard(game)
                    } else if showMesa {
                        Color.black.opacity(0.45)
                            .ignoresSafeArea()
                            .onTapGesture { showMesa = false }
                        mesaCard(game)
                            .frame(maxWidth: 460)
                    } else {
                        Button(action: { showMesa = true }) {
                            Text("Mesa")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(Theme.amber))
                        }
                    }
                }
            }
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            store.saveNow()
        }
        .onReceive(timer) { _ in
            guard scenePhase == .active, !showMesa, optionsRequest == nil else { return }
            store.tick()
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active { store.saveNow() }
        }
        .fullScreenCover(item: $optionsRequest) { request in
            OptionsHost(playerID: request.id)
                .environmentObject(store)
        }
    }

    private func resultCard(_ game: GameSession) -> some View {
        VStack(spacing: 12) {
            if game.isDraw {
                Text("Empate")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundColor(.white)
            } else {
                let winner = game.players.first { $0.id == game.winnerID }
                Text(winner?.name ?? "Vitória")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                Text("venceu")
                    .font(.system(size: 18))
                    .foregroundColor(.white.opacity(0.7))
                if let deck = winner?.deckName {
                    Text(deck)
                        .font(.system(size: 16))
                        .foregroundColor(Theme.amber)
                        .multilineTextAlignment(.center)
                }
            }
            if game.autoFinished {
                Button("Foi engano") { store.undoFinish() }
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(Theme.amber)
            } else {
                Button("Voltar à mesa") { store.undoFinish() }
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(Theme.amber)
            }
            Button("Fechar") { store.clearGame() }
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(.black)
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .background(Capsule().fill(Theme.amber))
        }
        .padding(28)
        .frame(maxWidth: 420)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color(hex: "#1A1E24")))
    }

    private func mesaCard(_ game: GameSession) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Mesa")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Button("Fechar") { showMesa = false }
                    .foregroundColor(Theme.amber)
            }

            if game.planechase {
                Text("Plano atual")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.55))
                TextField("Nome do plano", text: planeBinding)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                Button("Rolar dado planar") {
                    store.rollPlane()
                    Haptic.tap()
                }
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Theme.amber)
                if let roll = game.lastRoll {
                    Text(roll.title)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                    Text(rollHint(roll))
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.65))
                }
                Text("O dado tem 4 faces em branco, 1 planeswalk e 1 caos. O nome do plano fica com a mesa — o app não traz o texto das cartas.")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.45))
                Link("Regras de Planechase", destination: URL(string: "https://mtg.fandom.com/wiki/Planechase")!)
                    .font(.system(size: 14))
            }

            Text("Encerrar partida")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.55))
            ForEach(game.alivePlayers) { player in
                Button(player.name) {
                    store.endManually(winnerID: player.id)
                    showMesa = false
                }
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
            }
            Button("Empate") {
                store.endManually(winnerID: nil)
                showMesa = false
            }
            .foregroundColor(.white.opacity(0.8))

            Button("Recolher mesa") {
                showMesa = false
                store.showingGame = false
            }
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(Theme.amber)
        }
        .padding(22)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: "#1A1E24")))
        .padding(24)
    }

    private var planeBinding: Binding<String> {
        Binding(
            get: { store.game?.planeName ?? "" },
            set: { store.setPlaneName($0) }
        )
    }

    private func rollHint(_ roll: PlanarRoll) -> String {
        switch roll {
        case .blank: return "Nada acontece."
        case .planeswalk: return "A mesa anda de plano. Escreva o nome do novo plano."
        case .chaos: return "Role o caos do plano atual na carta."
        }
    }
}

struct OptionsHost: View {
    var playerID: UUID

    var body: some View {
        PlayerOptionsView(playerID: playerID)
            .background(Theme.background.ignoresSafeArea())
    }
}
