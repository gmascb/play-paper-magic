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
    var color: Color
    var text: Color
    var action: () -> Void

    var body: some View {
        Text(title)
            .font(.system(size: 44, weight: .medium))
            .foregroundColor(text)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(color))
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
