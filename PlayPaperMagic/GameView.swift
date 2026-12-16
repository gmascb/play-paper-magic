import SwiftUI

struct OptionsRequest: Identifiable {
    var id: UUID
}

private enum TablePrompt: Identifiable {
    case save
    case concede(UUID, String)

    var id: String {
        switch self {
        case .save:
            return "save"
        case .concede(let playerID, _):
            return "concede-\(playerID.uuidString)"
        }
    }
}

struct GameView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var showMesa = false
    @State private var showHistory = false
    @State private var colorRequest: OptionsRequest?
    @State private var prompt: TablePrompt?
    @State private var askRestart = false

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
                                onColor: { colorRequest = OptionsRequest(id: player.id) },
                                onConcede: { prompt = .concede(player.id, player.name) }
                            )
                            .seatRotation(
                                quarterTurns: player.quarterTurns ?? TableLayout.defaultQuarterTurns(row: slot.row),
                                in: rect
                            )
                        }
                    }

                    if game.finished {
                        resultCard(game)
                            .onAppear { offerToSave(game) }
                    } else if showMesa {
                        Color.black.opacity(0.45)
                            .ignoresSafeArea()
                            .onTapGesture {
                                showMesa = false
                                showHistory = false
                            }
                        Group {
                            if showHistory {
                                historyCard(game)
                            } else {
                                mesaCard(game)
                            }
                        }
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

                    if !game.finished && !showMesa {
                        ForEach(Array(game.players.enumerated()), id: \.element.id) { index, player in
                            if slots.indices.contains(index) {
                                rotateControl(player, slot: slots[index], in: geo.size)
                            }
                        }
                    }
                }
            }
        }
        .ignoresSafeArea(edges: .top)
        .statusBarHidden(true)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            store.saveNow()
        }
        .onReceive(timer) { _ in
            guard scenePhase == .active, !showMesa, colorRequest == nil, prompt == nil, !askRestart else { return }
            store.tick()
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active { store.saveNow() }
        }
        .fullScreenCover(item: $colorRequest) { request in
            PlayerColorView(playerID: request.id)
                .environmentObject(store)
        }
        .alert(item: $prompt) { item in
            switch item {
            case .save:
                return Alert(
                    title: Text("Salvar o resultado?"),
                    message: Text(saveMessage),
                    primaryButton: .default(Text("Salvar")) { store.recordResult() },
                    secondaryButton: .cancel(Text("Agora não")) { store.skipResult() }
                )
            case .concede(let playerID, let name):
                return Alert(
                    title: Text("Desistir?"),
                    message: Text("\(name) sai desta partida."),
                    primaryButton: .destructive(Text("Desistir")) { store.concede(playerID: playerID) },
                    secondaryButton: .cancel(Text("Cancelar"))
                )
            }
        }
        .background(
            RestartAlert(isPresented: $askRestart, onSave: {
                showMesa = false
                showHistory = false
                store.restart(saveCurrent: true)
            }, onDiscard: {
                showMesa = false
                showHistory = false
                store.restart(saveCurrent: false)
            })
        )
    }

    private func rotateControl(_ player: GamePlayer, slot: TableSlot, in size: CGSize) -> some View {
        let ink = inkColor(on: player.colorHex)
        let point = rotateAnchor(slot, in: size)
        return Button(action: { store.rotateSeat(playerID: player.id) }) {
            Image(systemName: "rotate.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(ink)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color(hex: player.colorHex)))
                .overlay(Circle().stroke(Color.black.opacity(0.45), lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel("Girar \(player.name)")
        .position(x: point.x, y: point.y)
    }

    /// Stays on the screen, beside Mesa, on the side of that seat. Turning the seat does not move it.
    private func rotateAnchor(_ slot: TableSlot, in size: CGSize) -> CGPoint {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let mid = CGFloat(max(slot.columns - 1, 0)) / 2
        let columnOffset = CGFloat(slot.column) - mid
        let x = center.x + columnOffset * 52
        let y = center.y + (slot.row == 0 ? -38 : 38)
        return CGPoint(x: x, y: y)
    }

    private var saveMessage: String {
        guard let game = store.game else { return "A partida entra na aba Resultados." }
        if game.isDraw { return "O empate entra na aba Resultados." }
        let winner = game.players.first { $0.id == game.winnerID }
        let name = winner?.name ?? "O vencedor"
        if let deck = winner?.deckName, !deck.isEmpty, deck != "Sem comandante" {
            return "\(name) venceu com \(deck). A vitória entra na aba Resultados."
        }
        return "\(name) venceu. A vitória entra na aba Resultados."
    }

    private func offerToSave(_ game: GameSession) {
        guard store.shouldOfferResult(gameID: game.id) else { return }
        DispatchQueue.main.async { prompt = .save }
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

            Button(action: { showHistory = true }) {
                HStack {
                    Text("Histórico")
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Theme.amber)
            }
            .buttonStyle(PlainButtonStyle())

            Button("Reiniciar partida") { askRestart = true }
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(Theme.amber)

            Text("Encerrar partida")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.55))
            ForEach(game.alivePlayers) { player in
                Button(player.name) {
                    store.endManually(winnerID: player.id)
                    showMesa = false
                    showHistory = false
                }
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
            }
            Button("Empate") {
                store.endManually(winnerID: nil)
                showMesa = false
                showHistory = false
            }
            .foregroundColor(.white.opacity(0.8))

            Button("Recolher mesa") {
                showMesa = false
                showHistory = false
                store.tab = .home
            }
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(Theme.amber)
        }
        .padding(22)
        .frame(maxWidth: 480)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: "#1A1E24")))
        .padding(24)
    }

    private func historyCard(_ game: GameSession) -> some View {
        let moves = (game.lifeLog ?? []).reversed()
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Histórico")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Button("Voltar") { showHistory = false }
                    .foregroundColor(Theme.amber)
            }
            if moves.isEmpty {
                Text("Nenhuma alteração ainda.")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.7))
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(moves)) { event in
                            HStack(spacing: 8) {
                                Text(LifeClock.string(from: event.date))
                                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.45))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(event.playerName)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Text(moveTitle(event))
                                        .font(.system(size: 13))
                                        .foregroundColor(.white.opacity(0.55))
                                }
                                Spacer(minLength: 8)
                                Text(signed(event.delta))
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(event.delta < 0 ? Color(hex: "#FF8D86") : Theme.amber)
                                Text("\(event.lifeAfter)")
                                    .font(.system(size: 15))
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                    }
                }
            }
        }
        .padding(22)
        .frame(maxWidth: 520, maxHeight: 640)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(hex: "#1A1E24")))
        .padding(24)
    }

    private func moveTitle(_ event: LifeEvent) -> String {
        switch event.kind ?? .life {
        case .life: return "Vida"
        case .poison: return "Veneno"
        case .experience: return "XP"
        case .rad: return "Rad"
        }
    }

    private func signed(_ value: Int) -> String {
        value > 0 ? "+\(value)" : "\(value)"
    }
}

private struct RestartAlert: UIViewControllerRepresentable {
    @Binding var isPresented: Bool
    var onSave: () -> Void
    var onDiscard: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        return controller
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {
        guard isPresented else {
            if let alert = context.coordinator.alert {
                context.coordinator.alert = nil
                alert.dismiss(animated: true)
            }
            return
        }
        guard context.coordinator.alert == nil, controller.presentedViewController == nil else { return }
        let alert = UIAlertController(
            title: "Reiniciar a partida?",
            message: "Quer salvar o resultado desta mesa antes de recomeçar?",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Salvar", style: .default) { _ in
            context.coordinator.alert = nil
            isPresented = false
            onSave()
        })
        alert.addAction(UIAlertAction(title: "Sem salvar", style: .default) { _ in
            context.coordinator.alert = nil
            isPresented = false
            onDiscard()
        })
        alert.addAction(UIAlertAction(title: "Cancelar", style: .cancel) { _ in
            context.coordinator.alert = nil
            isPresented = false
        })
        context.coordinator.alert = alert
        DispatchQueue.main.async {
            guard isPresented, context.coordinator.alert === alert else { return }
            guard let presenter = topPresenter(from: controller), presenter.presentedViewController == nil else { return }
            presenter.present(alert, animated: true)
        }
    }

    private func topPresenter(from controller: UIViewController) -> UIViewController? {
        let root = controller.view.window?.rootViewController ?? controller
        var top = root
        while let presented = top.presentedViewController { top = presented }
        return top
    }

    final class Coordinator {
        var alert: UIAlertController?
    }
}

private enum LifeClock {
    static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    static func string(from date: Date) -> String {
        formatter.string(from: date)
    }
}

