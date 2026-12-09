import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Estes valores abrem quando você cria um jogo novo. Um preset pode substituir eles.")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.62))

                stepper("Jogadores: \(store.settings.playerCount)", value: \.playerCount, range: 2...7)
                stepper("Vida inicial: \(store.settings.startingLife)", value: \.startingLife, range: 1...999)
                Stepper(value: minutesBinding, in: 0...240) {
                    Text(timeTitle)
                        .foregroundColor(.white)
                        .font(.system(size: 17))
                }

                Toggle(isOn: setting(\.planechase)) {
                    Text("Planechase")
                        .foregroundColor(.white)
                }
                .toggleStyle(SwitchToggleStyle(tint: Theme.amber))

                Text("A prioridade sempre passa no sentido horário. 0 minutos desliga o relógio. O tempo só corre para quem está com a prioridade, e em 0 segundos o jogador sai.")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.62))

                Text("Tudo fica neste iPad. O app não usa internet e não instala biblioteca nenhuma.")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.62))

                Text("Paper Magic 1.0 · iPadOS 15 ou mais novo")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.4))
            }
            .padding(24)
        }
        .screenBackground()
        .navigationBarTitle("Ajustes", displayMode: .inline)
    }

    private var timeTitle: String {
        let minutes = store.settings.secondsPerPlayer / 60
        return minutes == 0 ? "Tempo por jogador: sem limite" : "Tempo por jogador: \(minutes) min"
    }

    private func stepper(_ title: String, value: WritableKeyPath<AppSettings, Int>, range: ClosedRange<Int>) -> some View {
        Stepper(value: setting(value), in: range) {
            Text(title)
                .foregroundColor(.white)
                .font(.system(size: 17))
        }
    }

    private var minutesBinding: Binding<Int> {
        Binding(
            get: { store.settings.secondsPerPlayer / 60 },
            set: { newValue in
                store.settings.secondsPerPlayer = newValue * 60
                store.saveSoon()
            }
        )
    }

    private func setting<Value>(_ keyPath: WritableKeyPath<AppSettings, Value>) -> Binding<Value> {
        Binding(
            get: { store.settings[keyPath: keyPath] },
            set: { newValue in
                store.settings[keyPath: keyPath] = newValue
                store.saveSoon()
            }
        )
    }
}
