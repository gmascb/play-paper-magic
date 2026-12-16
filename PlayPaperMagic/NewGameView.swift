import SwiftUI

struct NewGameView: View {
    @EnvironmentObject private var store: AppStore

    @State private var playerCount = 4
    @State private var startingLife = 40
    @State private var minutes = 0
    @State private var bonusSeconds = 0
    @State private var selectedPresetID: UUID?
    @State private var loaded = false
    @State private var confirmReplace = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !store.presets.isEmpty {
                    Text("Preset")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.55))
                    ForEach(store.presets) { preset in
                        Button {
                            apply(preset)
                        } label: {
                            HStack {
                                Text(preset.name)
                                    .font(.system(size: 18, weight: .semibold))
                                Spacer()
                                Text("\(preset.playerCount) jogadores · \(preset.startingLife) de vida")
                                    .font(.system(size: 14))
                                    .foregroundColor(.white.opacity(0.6))
                            }
                            .foregroundColor(.white)
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(selectedPresetID == preset.id ? Theme.amber.opacity(0.28) : Theme.card)
                            )
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }

                Text("Ou escolha a mesa")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white.opacity(0.55))
                    .padding(.top, 6)

                stepperRow(title: "Jogadores: \(playerCount)", value: playerCount, range: 2...6) { newValue in
                    playerCount = newValue
                    selectedPresetID = nil
                }
                stepperRow(title: "Vida inicial: \(startingLife)", value: startingLife, range: 1...999) { newValue in
                    startingLife = newValue
                    selectedPresetID = nil
                }
                stepperRow(title: timeTitle, value: minutes, range: 0...240, step: 5) { newValue in
                    minutes = newValue
                    selectedPresetID = nil
                }
                stepperRow(title: bonusTitle, value: bonusSeconds, range: 0...180) { newValue in
                    bonusSeconds = newValue
                    selectedPresetID = nil
                }
                Text("0 minutos desliga o relógio. O tempo extra entra no relógio de quem passa a prioridade.")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.62))

                Text("Posição na tela")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white.opacity(0.55))
                tablePreview
                    .frame(height: 240)
                    .frame(maxWidth: .infinity)
                Text("Quatro jogadores fecham o quadrado. O quinto fica na ponta de cima e o sexto na de baixo. A prioridade segue o sentido horário, e o jogador 1 começa.")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.62))

                Button(action: askStart) {
                    Text("Começar")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.amber))
                }
            }
            .padding(24)
        }
        .screenBackground()
        .navigationBarTitle("Novo jogo", displayMode: .inline)
        .onAppear(perform: loadIfNeeded)
        .alert(isPresented: $confirmReplace) {
            Alert(
                title: Text("Substituir a partida atual?"),
                message: Text("A mesa em andamento será descartada."),
                primaryButton: .destructive(Text("Substituir")) { start() },
                secondaryButton: .cancel(Text("Cancelar"))
            )
        }
    }

    private var tablePreview: some View {
        GeometryReader { geo in
            let slots = TableLayout.slots(for: playerCount)
            ZStack {
                ForEach(slots) { slot in
                    let rect = TableLayout.frame(for: slot, in: geo.size, gap: 4)
                    Text("\(slot.index + 1)")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(inkColor(on: Mats.color(for: slot.index)))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: Mats.color(for: slot.index))))
                        .seatRotation(quarterTurns: TableLayout.defaultQuarterTurns(row: slot.row), in: rect)
                }
            }
        }
    }

    private func stepperRow(title: String, value: Int, range: ClosedRange<Int>, step: Int = 1, set: @escaping (Int) -> Void) -> some View {
        Stepper(value: Binding(get: { value }, set: set), in: range, step: step) {
            Text(title)
                .foregroundColor(.white)
                .font(.system(size: 17))
        }
    }

    private var timeTitle: String {
        minutes == 0 ? "Tempo por jogador: sem limite" : "Tempo por jogador: \(minutes) min"
    }

    private var bonusTitle: String {
        bonusSeconds == 0 ? "Tempo extra ao passar: nenhum" : "Tempo extra ao passar: \(bonusSeconds) s"
    }

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        playerCount = min(6, max(2, store.settings.playerCount))
        startingLife = store.settings.startingLife
        minutes = store.settings.secondsPerPlayer / 60
        bonusSeconds = store.settings.bonusSeconds ?? 0
    }

    private func apply(_ preset: Preset) {
        selectedPresetID = preset.id
        playerCount = min(6, max(2, preset.playerCount))
        startingLife = preset.startingLife
        minutes = preset.secondsPerPlayer / 60
        bonusSeconds = preset.bonusSeconds ?? store.settings.bonusSeconds ?? 0
    }

    private func askStart() {
        if store.game?.finished == false {
            confirmReplace = true
        } else {
            start()
        }
    }

    private func start() {
        let drafts = (0..<playerCount).map { index -> SeatDraft in
            if store.players.indices.contains(index) {
                let saved = store.players[index]
                let name = saved.name.trimmingCharacters(in: .whitespacesAndNewlines)
                return SeatDraft(
                    name: name.isEmpty ? "Jogador \(index + 1)" : name,
                    commander: saved.commander,
                    partner: ""
                )
            }
            return SeatDraft(name: "Jogador \(index + 1)", commander: "", partner: "")
        }
        store.startGame(
            drafts: drafts,
            life: startingLife,
            seconds: minutes * 60,
            bonus: bonusSeconds
        )
    }
}
