import SwiftUI

struct PlayerPanelView: View {
    @EnvironmentObject private var store: AppStore
    var playerID: UUID
    var isActive: Bool
    var onColor: () -> Void
    var onConcede: () -> Void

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
        let swipe = DragGesture(minimumDistance: 28).onEnded { value in
            guard abs(value.translation.width) > abs(value.translation.height) else { return }
            if value.translation.width < -40 { showingDamage = true }
            if value.translation.width > 40 { showingDamage = false }
        }
        return ZStack {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    SeatField(
                        text: player.name,
                        placeholder: "Nome",
                        ink: ink,
                        hex: player.colorHex,
                        size: 18,
                        weight: .semibold,
                        alignment: .leading
                    ) { store.setPlayerName(playerID: player.id, name: $0) }
                        .frame(maxWidth: .infinity, alignment: .leading)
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
                    Button(action: onColor) {
                        Circle()
                            .fill(Color(hex: player.colorHex))
                            .frame(width: 28, height: 28)
                            .overlay(Circle().stroke(ink, lineWidth: 2))
                    }
                    .buttonStyle(PlainButtonStyle())
                    .accessibilityLabel("Cor do fundo")
                }
                .foregroundColor(ink)

                if showingDamage {
                    damageList(player, game: game, ink: ink)
                        .simultaneousGesture(swipe)
                } else {
                    lifeRow(player, ink: ink)
                        .simultaneousGesture(swipe)
                    counterRow(player, ink: ink)
                    VStack(spacing: 4) {
                        ForEach(player.commanders) { commander in
                            HStack(spacing: 6) {
                                SeatField(
                                    text: commander.name,
                                    placeholder: "Comandante",
                                    ink: ink,
                                    hex: player.colorHex,
                                    size: 14,
                                    weight: .regular,
                                    alignment: .center
                                ) { store.setCommanderName(playerID: player.id, commanderID: commander.id, name: $0) }
                                if player.commanders.count > 1 {
                                    Button {
                                        store.removeCommander(playerID: player.id, commanderID: commander.id)
                                    } label: {
                                        Text("×")
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundColor(ink)
                                            .frame(width: 28, height: 28)
                                            .background(Circle().fill(buttonFill(on: player.colorHex)))
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                    .accessibilityLabel("Remover comandante")
                                }
                            }
                        }
                        if player.commanders.count < 2, game.finished == false {
                            Button {
                                store.addCommander(playerID: player.id)
                            } label: {
                                Text("+ Comandante")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(ink.opacity(0.75))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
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
                        if game.finished == false {
                            Button(action: onConcede) {
                                Text("Desistir")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(ink)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
            }
            .padding(12)
            .opacity(player.isEliminated ? 0.35 : 1)

            if player.isEliminated {
                VStack(spacing: 8) {
                    Text("FORA")
                        .font(.system(size: 28, weight: .heavy))
                    Text(player.eliminationReason ?? "")
                        .font(.system(size: 14, weight: .semibold))
                        .multilineTextAlignment(.center)
                    if game.finished == false {
                        Button("Voltar ao jogo") { store.rejoin(playerID: player.id) }
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.black.opacity(0.35)))
                            .buttonStyle(PlainButtonStyle())
                    }
                }
                .foregroundColor(.white)
                .padding(8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: player.colorHex))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.amber, lineWidth: isActive && !player.isEliminated ? 6 : 0)
        )
        .onChange(of: store.lifePulses[playerID]?.token) { _ in
            guard let pulse = store.lifePulses[playerID] else { return }
            let token = pulse.token
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                store.clearLifePulse(playerID: playerID, token: token)
            }
        }
    }

    private var lifeDelta: Int {
        store.lifePulses[playerID]?.delta ?? 0
    }

    private var lifeDeltaText: String {
        lifeDelta > 0 ? "+\(lifeDelta)" : "\(lifeDelta)"
    }

    private func lifeDeltaColor(_ ink: Color) -> Color {
        lifeDelta < 0 ? Color(hex: "#FF8D86") : ink
    }

    private func lifeRow(_ player: GamePlayer, ink: Color) -> some View {
        HStack(spacing: 8) {
            RepeatButton(title: "−", text: ink) {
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
                VStack(spacing: 0) {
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
                    Text(lifeDeltaText)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(lifeDeltaColor(ink))
                        .frame(height: 26)
                        .opacity(lifeDelta == 0 ? 0 : 1)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            RepeatButton(title: "+", text: ink) {
                guard !player.isEliminated else { return }
                store.changeLife(playerID: player.id, delta: 1)
                Haptic.tap()
            }
            .frame(width: 76)
        }
        .frame(maxHeight: .infinity)
    }

    private func counterRow(_ player: GamePlayer, ink: Color) -> some View {
        HStack(spacing: 6) {
            counterPill("Veneno", value: player.poison, warn: player.poison >= 10, ink: ink) { delta in
                nudge(player.id, delta: delta, value: \.poison, set: store.setPoison)
            }
            counterPill("XP", value: player.experience, warn: false, ink: ink) { delta in
                nudge(player.id, delta: delta, value: \.experience, set: store.setExperience)
            }
            counterPill("Rad", value: player.rad, warn: false, ink: ink) { delta in
                nudge(player.id, delta: delta, value: \.rad, set: store.setRad)
            }
        }
        .frame(height: 54)
    }

    private func nudge(_ playerID: UUID, delta: Int, value: KeyPath<GamePlayer, Int>, set: (UUID, Int) -> Void) {
        guard store.game?.finished == false,
              let current = store.game?.players.first(where: { $0.id == playerID }),
              !current.isEliminated else { return }
        let next = min(99, max(0, current[keyPath: value] + delta))
        guard next != current[keyPath: value] else { return }
        set(playerID, next)
        Haptic.tap()
    }

    private func counterPill(_ title: String, value: Int, warn: Bool, ink: Color, bump: @escaping (Int) -> Void) -> some View {
        let color = warn ? Color(hex: "#FF8D86") : ink
        return VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            HStack(spacing: 0) {
                CounterNudge(symbol: "−", ink: color) { bump(-1) }
                Text("\(value)")
                    .font(.system(size: 16, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(minWidth: 16)
                CounterNudge(symbol: "+", ink: color) { bump(1) }
            }
        }
        .foregroundColor(color)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.black.opacity(0.12)))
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

private struct SeatField: View {
    var text: String
    var placeholder: String
    var ink: Color
    var hex: String
    var size: CGFloat
    var weight: Font.Weight
    var alignment: TextAlignment
    var onChange: (String) -> Void

    @State private var draft = ""

    var body: some View {
        ZStack {
            if draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(placeholder)
                    .font(.system(size: size, weight: weight))
                    .foregroundColor(ink.opacity(0.42))
                    .frame(maxWidth: .infinity, alignment: frameAlignment)
                    .padding(.horizontal, 8)
                    .allowsHitTesting(false)
            }
            TextField("", text: $draft, onCommit: dismissKeyboard)
                .textFieldStyle(PlainTextFieldStyle())
                .font(.system(size: size, weight: weight))
                .foregroundColor(ink)
                .accentColor(ink)
                .multilineTextAlignment(alignment)
                .autocapitalization(.words)
                .disableAutocorrection(true)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
        }
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(hex: hex))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(ink.opacity(0.28), lineWidth: 1)
        )
        .onAppear { draft = text }
        .onChange(of: draft) { value in
            guard value != text else { return }
            onChange(value)
        }
        .onChange(of: text) { value in
            guard value != draft else { return }
            draft = value
        }
    }

    private var frameAlignment: Alignment {
        switch alignment {
        case .center: return .center
        case .trailing: return .trailing
        default: return .leading
        }
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

private struct CounterNudge: View {
    var symbol: String
    var ink: Color
    var action: () -> Void

    @StateObject private var repeater = PressRepeater()

    var body: some View {
        Text(symbol)
            .font(.system(size: 18, weight: .bold))
            .foregroundColor(ink)
            .frame(maxWidth: .infinity, minHeight: 32)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in repeater.begin(action) }
                    .onEnded { _ in repeater.end() }
            )
            .onDisappear { repeater.end() }
    }
}

struct PlayerColorView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.presentationMode) private var presentationMode
    var playerID: UUID

    private var player: GamePlayer? { store.game?.players.first { $0.id == playerID } }

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Spacer()
                Button("Fechar") { presentationMode.wrappedValue.dismiss() }
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(Theme.amber)
            }
            if let player {
                SeatColorPicker(hex: player.colorHex) { hex in
                    store.setColor(playerID: player.id, hex: hex)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .screenBackground()
    }
}

struct SeatColorPicker: View {
    var hex: String
    var onPick: (String) -> Void

    @State private var hue: Double = 0.62
    @State private var saturation: Double = 0.6
    @State private var brightness: Double = 0.55
    @State private var ready = false

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 0) {
                currentColor
                    .frame(width: 148)
                saturationField
            }
            .frame(height: 210)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )

            hueBar
                .frame(height: 32)
        }
        .frame(maxWidth: 760)
        .onAppear {
            guard !ready else { return }
            ready = true
            adopt(hex)
        }
        .onChange(of: hex) { value in
            guard ready, normalize(value) != currentHex else { return }
            adopt(value)
        }
    }

    private var currentColor: Color {
        Color(hue: hue, saturation: saturation, brightness: brightness)
    }

    private var pureHue: Color {
        Color(hue: hue, saturation: 1, brightness: 1)
    }

    private var currentHex: String {
        let ui = UIColor(hue: CGFloat(hue), saturation: CGFloat(saturation), brightness: CGFloat(brightness), alpha: 1)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        ui.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return String(format: "#%02X%02X%02X", Int((red * 255).rounded()), Int((green * 255).rounded()), Int((blue * 255).rounded()))
    }

    private var saturationField: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            ZStack {
                LinearGradient(gradient: Gradient(colors: [.white, pureHue]), startPoint: .leading, endPoint: .trailing)
                LinearGradient(gradient: Gradient(colors: [Color.black.opacity(0), .black]), startPoint: .top, endPoint: .bottom)
                ring
                    .position(
                        x: clamp(CGFloat(saturation) * width, size: width),
                        y: clamp(CGFloat(1 - brightness) * height, size: height)
                    )
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard width > 0, height > 0 else { return }
                        saturation = min(1, max(0, value.location.x / width))
                        brightness = min(1, max(0, 1 - (value.location.y / height)))
                        publish()
                    }
                    .onEnded { _ in Haptic.tap() }
            )
        }
    }

    private var hueBar: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            ZStack {
                Capsule()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: hueStops),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 14)
                Circle()
                    .fill(pureHue)
                    .frame(width: 26, height: 26)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3))
                    .shadow(color: Color.black.opacity(0.35), radius: 2, y: 1)
                    .position(x: clamp(CGFloat(hue) * width, size: width, inset: 13), y: height / 2)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard width > 0 else { return }
                        hue = min(1, max(0, value.location.x / width))
                        publish()
                    }
                    .onEnded { _ in Haptic.tap() }
            )
        }
    }

    private var hueStops: [Color] {
        (0...6).map { Color(hue: Double($0) / 6, saturation: 1, brightness: 1) }
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(Color.black.opacity(0.55), lineWidth: 4)
            Circle().stroke(Color.white, lineWidth: 2)
        }
        .frame(width: 22, height: 22)
    }

    private func clamp(_ point: CGFloat, size: CGFloat, inset: CGFloat = 12) -> CGFloat {
        min(size - inset, max(inset, point))
    }

    private func publish() {
        let next = currentHex
        guard normalize(hex) != next else { return }
        onPick(next)
    }

    private func adopt(_ value: String) {
        let (red, green, blue) = Contrast.channels(value)
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        UIColor(red: red, green: green, blue: blue, alpha: 1).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        if s > 0.001 { hue = Double(h) }
        saturation = Double(s)
        brightness = Double(b)
    }

    private func normalize(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
}
