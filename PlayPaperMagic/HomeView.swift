import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                Text("Paper Magic")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 28)
                    .padding(.top, 28)
                    .padding(.bottom, 18)

                if store.game != nil {
                    Button {
                        store.showingGame = true
                    } label: {
                        menuLabel(store.game?.finished == true ? "Ver resultado" : "Continuar partida")
                    }
                    .buttonStyle(PlainButtonStyle())
                    divider
                }

                NavigationLink(destination: NewGameView()) {
                    menuLabel("Novo jogo")
                }
                .buttonStyle(PlainButtonStyle())
                divider

                NavigationLink(destination: SettingsView()) {
                    menuLabel("Ajustes")
                }
                .buttonStyle(PlainButtonStyle())
                divider

                NavigationLink(destination: PlayersView()) {
                    menuLabel("Jogadores")
                }
                .buttonStyle(PlainButtonStyle())
                divider

                NavigationLink(destination: DashboardView()) {
                    menuLabel("Resultados")
                }
                .buttonStyle(PlainButtonStyle())

                Spacer(minLength: 0)
            }
            .screenBackground()
            .navigationBarHidden(true)
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .fullScreenCover(isPresented: $store.showingGame) {
            GameView()
                .environmentObject(store)
        }
    }

    private func menuLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 28, weight: .semibold))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.12))
            .frame(height: 1)
            .padding(.horizontal, 28)
    }
}
