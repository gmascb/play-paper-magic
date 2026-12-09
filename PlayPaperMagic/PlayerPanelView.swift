import SwiftUI

struct PlayerPanelView: View {
    @EnvironmentObject private var store: AppStore
    var playerID: UUID
    var isActive: Bool
    var onOptions: () -> Void

    @State private var showingDamage = false
    @State private var editingLife = false
    @State private var lifeDraft = ""

    private var player: GamePlayer? {
        store.game?.players.first { $0.id == playerID }
    }

    var body: some View {
        if let player, let game = store.game {
            panel(player, game: game)
        } else {
            Color.clear
        }
    }

    private func panel(_ player: GamePlayer, game: GameSession) -> some View {
        let ink = inkColor(on: player.colorHex)
        return ZStack {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Text(player.name)
                        .font(.system(size: 18, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 4)
                    if game.timerEnabled {
                        Text(ClockFormat.string(from: player.timeRemaining))
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                            .foregroundColor(player.timeRemaining <= 60 && player.timeRemaining > 0 ? Color(hex: "#FF8D86") : ink)
                    }
                    Button(showingDamage ? "Vida" : "Dano") { showingDamage.toggle() }
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(buttonFill(on: player.colorHex)))
                        .buttonStyle(PlainButtonStyle())
                    Button("Opções") { onOptions() }
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(buttonFill(on: player.colorHex)))
                        .buttonStyle(PlainButtonStyle())
                }
                .foregroundColor(ink)

                if showingDamage {
                    damageList(player, game: game, ink: ink)
                } else {
                    lifeRow(player, ink: ink)
                    counterRow(player, ink: ink)
                    Text(player.deckName)
                        .font(.system(size: 14))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundColor(ink.opacity(0.8))
                    if !player.isEliminated {
                        Button(action: pass) {
                            Text(isActive ? "Passar prioridade" : "Prioridade")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(ink)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(buttonFill(on: player.colorHex)))
                        }
                        .buttonStyle(PlainButtonStyle())
                        .disabled(!isActive)
                        .opacity(isActive ? 1 : 0.4)
                    }
                }
            }
            .padding(12)
            .opacity(player.isEliminated ? 0.35 : 1)

            if player.isEliminated {
                VStack(spacing: 4) {
                    Text("FORA")
                        .font(.system(size: 28, weight: .heavy))
                    Text(player.eliminationReason ?? "")
                        .font(.system(size: 14, weight: .semibold))
                        .multilineTextAlignment(.center)
                }
                .foregroundColor(.white)
                .padding(8)
                .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: player.colorHex))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.amber, lineWidth: isActive && !player.isEliminated ? 6 : 0)
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 28).onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                if value.translation.width < -40 { showingDamage = true }
                if value.translation.width > 40 { showingDamage = false }
            }
        )
    }

    private func lifeRow(_ player: GamePlayer, ink: Color) -> some View {
        HStack(spacing: 8) {
            RepeatButton(title: "−", color: buttonFill(on: player.colorHex), text: ink) {
                guard !player.isEliminated else { return }
                store.changeLife(playerID: player.id, delta: -1)
                Haptic.tap()
            }
            .frame(width: 76)

            if editingLife {
                VStack(spacing: 6) {
                    TextField("Vida", text: $lifeDraft)
                        .keyboardType(.numbersAndPunctuation)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(ink)
                    Button("OK") { commitLife() }
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(ink)
                        .buttonStyle(PlainButtonStyle())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Button(action: {
                    lifeDraft = "\(player.life)"
                    editingLife = true
                }) {
                    Text("\(player.life)")
                        .font(.system(size: lifeFont(player: player), weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.4)
                        .lineLimit(1)
                        .foregroundColor(player.life <= 0 ? Color(hex: "#FF8D86") : ink)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(PlainButtonStyle())
            }

            RepeatButton(title: "+", color: buttonFill(on: player.colorHex), text: ink) {
                guard !player.isEliminated else { return }
                store.changeLife(playerID: player.id, delta: 1)
                Haptic.tap()
            }
            .frame(width: 76)
        }
        .frame(maxHeight: .infinity)
    }

    private func counterRow(_ player: GamePlayer, ink: Color) -> some View {
        HStack(spacing: 8) {
            counterPill("Veneno", value: player.poison, warn: player.poison >= 10, ink: ink)
            counterPill("XP", value: player.experience, warn: false, ink: ink)
            counterPill("Rad", value: player.rad, warn: false, ink: ink)
        }
    }

    private func counterPill(_ title: String, value: Int, warn: Bool, ink: Color) -> some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
            Text("\(value)")
                .font(.system(size: 16, weight: .bold))
        }
        .foregroundColor(warn ? Color(hex: "#FF8D86") : ink)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.black.opacity(0.12)))
    }

    private func damageList(_ player: GamePlayer, game: GameSession, ink: Color) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                let opponents = game.players.filter { $0.id != player.id }
                if opponents.isEmpty {
                    Text("Nenhum oponente")
                        .foregroundColor(ink)
                }
                ForEach(opponents) { opponent in
                    Text(opponent.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(ink)
                    ForEach(opponent.commanders) { commander in
                        let amount = player.damage(from: opponent.id, commander: commander.id)
                        HStack {
                            Text(commander.name.isEmpty ? "Comandante" : commander.name)
                                .font(.system(size: 14))
                                .lineLimit(1)
                                .foregroundColor(ink)
                            Spacer()
                            Button("−") {
                                store.changeDamage(to: player.id, from: opponent.id, commander: commander.id, delta: -1)
                            }
                            Text("\(amount)")
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .foregroundColor(amount >= 15 ? Color(hex: "#FF8D86") : ink)
                                .frame(minWidth: 32)
                            Button("+") {
                                store.changeDamage(to: player.id, from: opponent.id, commander: commander.id, delta: 1)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .buttonStyle(PlainButtonStyle())
                        .foregroundColor(ink)
                    }
                }
                Text("21 de um mesmo comandante elimina o jogador. Deslize para voltar à vida.")
                    .font(.system(size: 12))
                    .foregroundColor(ink.opacity(0.75))
            }
        }
    }

    private func lifeFont(player: GamePlayer) -> CGFloat {
        let digits = String(player.life).count
        if digits >= 4 { return 54 }
        if digits == 3 { return 68 }
        return 84
    }

    private func pass() {
        Haptic.tap()
        store.passPriority()
    }

    private func commitLife() {
        let trimmed = lifeDraft.trimmingCharacters(in: .whitespaces)
        if let value = Int(trimmed) {
            store.setLife(playerID: playerID, value: value)
        }
        editingLife = false
    }
}

struct PlayerOptionsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.presentationMode) private var presentationMode
    var playerID: UUID

    private var player: GamePlayer? { store.game?.players.first { $0.id == playerID } }

    var body: some View {
        ScrollView {
            if let player {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(player.name)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Button("Fechar") { presentationMode.wrappedValue.dismiss() }
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Theme.amber)
                    }

                    Text("Cor do fundo")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.6))
                    colorGrid(selected: player.colorHex)
                    HStack(spacing: 12) {
                        Text("92")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundColor(inkColor(on: player.colorHex))
                            .frame(width: 96, height: 72)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: player.colorHex)))
                        Text(Contrast.useWhiteText(on: player.colorHex) ? "Fundo escuro, número branco" : "Fundo claro, número preto")
                            .font(.system(size: 15))
                            .foregroundColor(.white.opacity(0.75))
                    }

                    counterStepper("Veneno", value: player.poison) { store.setPoison(playerID: player.id, value: $0) }
                    counterStepper("Experiência", value: player.experience) { store.setExperience(playerID: player.id, value: $0) }
                    counterStepper("Rad", value: player.rad) { store.setRad(playerID: player.id, value: $0) }
                    Text("Veneno em 10 é letal no commander, mas o app só avisa. Dano de comandante em 21 elimina.")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.5))

                    Text("Criaturas de comandante")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.6))
                    ForEach(player.commanders) { commander in
                        HStack {
                            TextField("Nome", text: commanderBinding(commander.id))
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                            if player.commanders.count > 1 {
                                Button("Remover") {
                                    store.removeCommander(playerID: player.id, commanderID: commander.id)
                                }
                                .foregroundColor(Color(hex: "#E07A72"))
                            }
                        }
                    }
                    Button("Adicionar criatura") { store.addCommander(playerID: player.id) }
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Theme.amber)

                    if player.isEliminated && store.game?.finished == false {
                        Button("Voltar ao jogo") { store.rejoin(playerID: player.id) }
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(Theme.amber)
                    } else if store.game?.finished == false {
                        Button("Desistir") { store.concede(playerID: player.id) }
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(Color(hex: "#E07A72"))
                    }
                }
                .padding(24)
            }
        }
        .screenBackground()
    }

    private func colorGrid(selected: String) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 6)
        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(Mats.picker, id: \.self) { hex in
                Button(action: { store.setColor(playerID: playerID, hex: hex) }) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(hex: hex))
                        .frame(height: 36)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.white, lineWidth: selected.lowercased() == hex.lowercased() ? 3 : 0)
                        )
                }
            }
        }
    }

    private func counterStepper(_ title: String, value: Int, set: @escaping (Int) -> Void) -> some View {
        Stepper(value: Binding(get: { value }, set: set), in: 0...99) {
            Text("\(title): \(value)")
                .foregroundColor(.white)
                .font(.system(size: 17))
        }
    }

    private func commanderBinding(_ id: UUID) -> Binding<String> {
        Binding(
            get: { player?.commanders.first { $0.id == id }?.name ?? "" },
            set: { store.setCommanderName(playerID: playerID, commanderID: id, name: $0) }
        )
    }
}
