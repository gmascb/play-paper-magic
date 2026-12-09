import SwiftUI

struct NewGameView: View {
    @EnvironmentObject private var store: AppStore

    @State private var playerCount = 4
    @State private var startingLife = 40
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

                stepperRow(title: "Jogadores: \(playerCount)", value: playerCount, range: 2...7) { newValue in
                    playerCount = newValue
                    selectedPresetID = nil
                }
                stepperRow(title: "Vida inicial: \(startingLife)", value: startingLife, range: 1...999) { newValue in
                    startingLife = newValue
                    selectedPresetID = nil
                }

                Text("Posição na tela")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white.opacity(0.55))
                tablePreview
                    .frame(height: 240)
                    .frame(maxWidth: .infinity)
                Text("Quatro jogadores fecham o quadrado. Do quinto em diante, o lugar fica na ponta. A prioridade segue o sentido horário, e o jogador 1 começa.")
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
                        .frame(width: rect.width, height: rect.height)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: Mats.color(for: slot.index))))
                        .position(x: rect.midX, y: rect.midY)
                }
            }
        }
    }

    private func stepperRow(title: String, value: Int, range: ClosedRange<Int>, set: @escaping (Int) -> Void) -> some View {
        Stepper(value: Binding(get: { value }, set: set), in: range) {
            Text(title)
                .foregroundColor(.white)
                .font(.system(size: 17))
        }
    }

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        playerCount = min(7, max(2, store.settings.playerCount))
        startingLife = store.settings.startingLife
    }

    private func apply(_ preset: Preset) {
        selectedPresetID = preset.id
        playerCount = min(7, max(2, preset.playerCount))
        startingLife = preset.startingLife
    }

    private func askStart() {
        if store.game?.finished == false {
            confirmReplace = true
        } else {
            start()
        }
    }

    private func start() {
        let preset = store.presets.first { $0.id == selectedPresetID }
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
            seconds: preset?.secondsPerPlayer ?? store.settings.secondsPerPlayer,
            planechase: preset?.planechase ?? store.settings.planechase
        )
    }
}
