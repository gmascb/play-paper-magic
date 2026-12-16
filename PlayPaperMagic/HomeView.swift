import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        Group {
            switch store.tab {
            case .home:
                HomeView()
            case .settings:
                NavigationView { SettingsView() }
                    .navigationViewStyle(StackNavigationViewStyle())
            case .results:
                NavigationView { DashboardView() }
                    .navigationViewStyle(StackNavigationViewStyle())
            case .play:
                if store.game != nil {
                    GameView()
                } else {
                    NavigationView { NewGameView() }
                        .navigationViewStyle(StackNavigationViewStyle())
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AppTabBar(selection: $store.tab, game: store.game)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .background(Theme.background.ignoresSafeArea())
    }
}

struct HomeView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                Text("Play Paper Magic")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 28)
                    .padding(.top, 28)
                    .padding(.bottom, 18)

                if store.game != nil {
                    Button {
                        store.tab = .play
                    } label: {
                        menuLabel(store.game?.finished == true ? "Ver resultado" : "Continuar partida")
                    }
                    .buttonStyle(PlainButtonStyle())
                    divider
                }

                if store.game == nil {
                    Button {
                        store.tab = .play
                    } label: {
                        menuLabel("Novo jogo")
                    }
                    .buttonStyle(PlainButtonStyle())
                } else {
                    NavigationLink(destination: NewGameView()) {
                        menuLabel("Novo jogo")
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                divider

                Button {
                    store.tab = .settings
                } label: {
                    menuLabel("Ajustes")
                }
                .buttonStyle(PlainButtonStyle())
                divider

                NavigationLink(destination: PlayersView()) {
                    menuLabel("Jogadores")
                }
                .buttonStyle(PlainButtonStyle())
                divider

                Button {
                    store.tab = .results
                } label: {
                    menuLabel("Resultados")
                }
                .buttonStyle(PlainButtonStyle())

                Spacer(minLength: 0)
            }
            .screenBackground()
            .navigationBarHidden(true)
        }
        .navigationViewStyle(StackNavigationViewStyle())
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
