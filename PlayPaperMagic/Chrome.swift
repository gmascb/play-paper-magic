import SwiftUI
import UIKit

extension Color {
    init(hex: String) {
        let channels = Contrast.channels(hex)
        self.init(UIColor(red: channels.0, green: channels.1, blue: channels.2, alpha: 1))
    }
}

enum Theme {
    static let background = Color(hex: "#101418")
    static let card = Color.white.opacity(0.06)
    static let amber = Color(hex: "#E2B15A")
    static let inkOnDark = Color.white
}

func inkColor(on hex: String) -> Color {
    Contrast.useWhiteText(on: hex) ? .white : .black
}

extension View {
    /// Lays the seat out in its own orientation, then turns it so a 90° step still fills the same rectangle.
    func seatRotation(quarterTurns: Int, in rect: CGRect) -> some View {
        let turns = ((quarterTurns % 4) + 4) % 4
        let swapped = turns % 2 == 1
        return frame(width: swapped ? rect.height : rect.width, height: swapped ? rect.width : rect.height)
            .rotationEffect(.degrees(Double(turns) * 90))
            .frame(width: rect.width, height: rect.height)
            .clipped()
            .contentShape(Rectangle())
            .position(x: rect.midX, y: rect.midY)
    }
}

func buttonFill(on hex: String) -> Color {
    let channels = Contrast.channels(hex)
    let mix: (Double) -> Double = Contrast.useWhiteText(on: hex)
        ? { min(1, $0 + 0.18) }
        : { max(0, $0 - 0.12) }
    return Color(UIColor(red: mix(channels.0), green: mix(channels.1), blue: mix(channels.2), alpha: 1))
}

struct ScreenBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Theme.background.ignoresSafeArea())
    }
}

extension View {
    func screenBackground() -> some View { modifier(ScreenBackground()) }
    func feltBackground() -> some View { modifier(FeltScreen()) }
}

private struct FeltScreen: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(FeltBackground().ignoresSafeArea())
    }
}

struct FeltBackground: View {
    var body: some View {
        ZStack {
            Color(hex: "#4A2C22")
            ManaCluster()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }
}

private struct ManaCluster: View {
    private let bead: CGFloat = 22

    var body: some View {
        ZStack {
            beadView(Color(hex: "#C4A56A")).offset(y: -34)
            beadView(Color(hex: "#3E7344")).offset(x: -30, y: -6)
            beadView(Color(hex: "#3A6484")).offset(x: 30, y: -6)
            beadView(Color(hex: "#8E3A32")).offset(x: -16, y: 26)
            beadView(Color(hex: "#2A2A2A")).offset(x: 16, y: 26)
        }
        .frame(width: 110, height: 100)
    }

    private func beadView(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(width: bead, height: bead)
            .overlay(Circle().stroke(Color.black.opacity(0.22), lineWidth: 1))
    }
}

struct MenuCard: View {
    var title: String
    var subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(.white)
            Text(subtitle)
                .font(.system(size: 15))
                .foregroundColor(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
    }
}

struct RepeatButton: View {
    var title: String
    var text: Color
    var action: () -> Void

    var body: some View {
        Text(title)
            .font(.system(size: 44, weight: .medium))
            .foregroundColor(text)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(text, lineWidth: 2)
            )
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in repeater.begin(action) }
                    .onEnded { _ in repeater.end() }
            )
            .onDisappear { repeater.end() }
    }

    @StateObject private var repeater = PressRepeater()
}

final class PressRepeater: ObservableObject {
    private var timer: Timer?
    private var started = false

    func begin(_ action: @escaping () -> Void) {
        guard !started else { return }
        started = true
        action()
        let delay = Timer(timeInterval: 0.38, repeats: false) { [weak self] _ in
            guard let self else { return }
            let repeating = Timer(timeInterval: 0.07, repeats: true) { _ in action() }
            self.timer = repeating
            RunLoop.main.add(repeating, forMode: .common)
        }
        timer = delay
        RunLoop.main.add(delay, forMode: .common)
    }

    func end() {
        timer?.invalidate()
        timer = nil
        started = false
    }
}

enum Haptic {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

struct AppTabBar: View {
    @Binding var selection: AppTab
    var game: GameSession?

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.white.opacity(0.14))
                .frame(height: 0.5)
            HStack(spacing: 0) {
                item(.home, "Início", "house.fill", live: false)
                item(.settings, "Ajustes", "gearshape.fill", live: false)
                item(.results, "Resultados", "chart.bar.fill", live: false)
                item(.play, playTitle, playIcon, live: game?.finished == false)
            }
            .padding(.top, 7)
            .padding(.bottom, 4)
        }
        .background(Color.black.ignoresSafeArea(edges: .bottom))
    }

    private var playTitle: String {
        game == nil ? "Jogar" : "Mesa"
    }

    private var playIcon: String {
        game == nil ? "plus.circle.fill" : "square.grid.2x2.fill"
    }

    private func item(_ tab: AppTab, _ title: String, _ icon: String, live: Bool) -> some View {
        let selected = selection == tab
        return Button {
            if selection != tab {
                Haptic.tap()
                selection = tab
            }
        } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .semibold))
                        .frame(height: 22)
                    if live {
                        Circle()
                            .fill(Theme.amber)
                            .frame(width: 7, height: 7)
                            .offset(x: 4, y: -2)
                    }
                }
                Text(title)
                    .font(.system(size: 10, weight: selected ? .bold : .medium))
                    .lineLimit(1)
            }
            .foregroundColor(selected ? .white : Color.white.opacity(0.42))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
