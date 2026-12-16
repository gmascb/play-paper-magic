import Foundation

/// Brightness of a hex color, used to pick black or white digits.
/// sRGB channels are weighted the way the eye sees them (green counts more than blue).
enum Contrast {
    static func useWhiteText(on hex: String) -> Bool {
        let (r, g, b) = channels(hex)
        let brightness = 0.299 * r + 0.587 * g + 0.114 * b
        return brightness < 0.62
    }

    static func channels(_ hex: String) -> (Double, Double, Double) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        var value: UInt64 = 0
        Scanner(string: text).scanHexInt64(&value)
        guard text.count == 6 else { return (0.1, 0.12, 0.14) }
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        return (r, g, b)
    }
}

enum Mats {
    static let seats = [
        "#1F4E79",
        "#8C2F39",
        "#1E6B45",
        "#8A6A12",
        "#4C3B6E",
        "#1F6F78",
        "#6B3A2A",
    ]

    static func color(for index: Int) -> String {
        seats[index % seats.count]
    }
}

struct TableSlot: Identifiable, Equatable {
    var index: Int
    var row: Int
    var column: Int
    var columns: Int
    var id: Int { index }
}

enum TableLayout {
    static let minimumPlayers = 2
    static let maximumPlayers = 6

    /// Two rows. Four players fill a square. From the fifth on, each new player sits at the right tip.
    static func slots(for count: Int) -> [TableSlot] {
        let n = min(maximumPlayers, max(minimumPlayers, count))
        var placed: [(row: Int, column: Int)]
        if n <= 2 {
            placed = (0..<n).map { (row: $0, column: 0) }
        } else if n == 3 {
            placed = [(0, 0), (0, 1), (1, 0)]
        } else {
            placed = [(0, 0), (0, 1), (1, 0), (1, 1)]
            var next = 4
            var column = 2
            while next < n {
                placed.append((row: 0, column: column))
                next += 1
                if next < n {
                    placed.append((row: 1, column: column))
                    next += 1
                }
                column += 1
            }
        }
        let columns = (placed.map(\.column).max() ?? 0) + 1
        return placed.enumerated().map { index, item in
            TableSlot(index: index, row: item.row, column: item.column, columns: columns)
        }
    }

    static func frame(for slot: TableSlot, in size: CGSize, gap: CGFloat) -> CGRect {
        let rowHeight = size.height / 2
        let columnWidth = size.width / CGFloat(max(slot.columns, 1))
        let rect = CGRect(
            x: CGFloat(slot.column) * columnWidth,
            y: CGFloat(slot.row) * rowHeight,
            width: columnWidth,
            height: rowHeight
        )
        return rect.insetBy(dx: gap, dy: gap)
    }

    /// Top row faces the players sitting opposite the iPad. Bottom row stays upright.
    static func defaultQuarterTurns(row: Int) -> Int {
        row == 0 ? 2 : 0
    }

    /// Clockwise around the table: across the top, then back along the bottom.
    static func turnOrder(for count: Int) -> [Int] {
        let seats = slots(for: count)
        let top = seats.filter { $0.row == 0 }.sorted { $0.column < $1.column }.map(\.index)
        let bottom = seats.filter { $0.row == 1 }.sorted { $0.column > $1.column }.map(\.index)
        return top + bottom
    }
}

struct PlayerProfile: Codable, Identifiable, Equatable {
    var id: UUID
    var name: String
    var commander: String
}

struct Preset: Codable, Identifiable, Equatable {
    var id: UUID
    var name: String
    var playerCount: Int
    var startingLife: Int
    var secondsPerPlayer: Int
    var bonusSeconds: Int?
}

struct AppSettings: Codable, Equatable {
    var playerCount: Int
    var startingLife: Int
    var secondsPerPlayer: Int
    var bonusSeconds: Int?
    var appliedClockDefault: Bool?

    static let standard = AppSettings(
        playerCount: 4,
        startingLife: 40,
        secondsPerPlayer: 15 * 60,
        bonusSeconds: 0,
        appliedClockDefault: true
    )

    func asPreset(name: String) -> Preset {
        Preset(
            id: UUID(),
            name: name,
            playerCount: playerCount,
            startingLife: startingLife,
            secondsPerPlayer: secondsPerPlayer,
            bonusSeconds: bonusSeconds
        )
    }
}

struct CommanderCard: Codable, Identifiable, Equatable {
    var id: UUID
    var name: String
}

struct DamageMark: Codable, Identifiable, Equatable {
    var id: UUID
    var fromPlayer: UUID
    var commanderID: UUID
    var amount: Int
}

struct GamePlayer: Codable, Identifiable, Equatable {
    var id: UUID
    var name: String
    var commanders: [CommanderCard]
    var life: Int
    var poison: Int
    var experience: Int
    var rad: Int
    var colorHex: String
    var isEliminated: Bool
    var eliminationReason: String?
    var timeRemaining: Int
    var damages: [DamageMark]
    var quarterTurns: Int? = nil

    var deckName: String {
        let names = commanders.map(\.name).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return names.isEmpty ? "Sem comandante" : names.joined(separator: " + ")
    }

    func damage(from player: UUID, commander: UUID) -> Int {
        damages.first { $0.fromPlayer == player && $0.commanderID == commander }?.amount ?? 0
    }
}

struct UndoMark: Codable, Equatable {
    enum Kind: String, Codable { case damage, time, concede }
    var kind: Kind
    var playerID: UUID
    var fromPlayer: UUID?
    var commanderID: UUID?
    var previousDamage: Int?
    var previousTime: Int?
}

struct MatchPlayer: Codable, Equatable {
    var name: String
    var commander: String
    var life: Int?
    var poison: Int?
    var experience: Int?
    var rad: Int?
    var eliminated: Bool?
    var eliminationReason: String?
}

struct MatchRecord: Codable, Identifiable, Equatable {
    var id: UUID
    var gameID: UUID
    var date: Date
    var winnerName: String?
    var winnerCommander: String?
    var players: [MatchPlayer]
    var interrupted: Bool?
}

struct DeckStat: Identifiable, Equatable {
    var name: String
    var commander: String
    var wins: Int
    var games: Int
    var id: String { "\(name)|\(commander)" }
}

enum MoveKind: String, Codable, Equatable {
    case life
    case poison
    case experience
    case rad
}

struct LifeEvent: Codable, Identifiable, Equatable {
    var id: UUID
    var date: Date
    var playerID: UUID
    var playerName: String
    var delta: Int
    var lifeAfter: Int
    var kind: MoveKind?
}

struct GameSession: Codable, Identifiable, Equatable {
    var id: UUID
    var players: [GamePlayer]
    var activeIndex: Int
    var startingLife: Int
    var secondsPerPlayer: Int
    var bonusSeconds: Int?
    var lifeLog: [LifeEvent]?
    var startedAt: Date
    var finished: Bool
    var autoFinished: Bool
    var isDraw: Bool
    var winnerID: UUID?
    var lastUndo: UndoMark?

    var timerEnabled: Bool { secondsPerPlayer > 0 }

    var alivePlayers: [GamePlayer] { players.filter { !$0.isEliminated } }

    mutating func pass() {
        let order = TableLayout.turnOrder(for: players.count)
        guard !order.isEmpty else { return }
        let start = order.firstIndex(of: activeIndex) ?? 0
        for offset in 1...order.count {
            let index = order[(start + offset) % order.count]
            if players.indices.contains(index), !players[index].isEliminated {
                activeIndex = index
                return
            }
        }
    }

    @discardableResult
    mutating func changeDamage(to target: UUID, from opponent: UUID, commander: UUID, delta: Int) -> Int {
        guard !finished, let targetIndex = players.firstIndex(where: { $0.id == target }) else { return 0 }
        guard let commanderName = commanderName(player: opponent, commander: commander) else { return 0 }
        var marks = players[targetIndex].damages
        let existing = marks.firstIndex { $0.fromPlayer == opponent && $0.commanderID == commander }
        let before = existing.map { marks[$0].amount } ?? 0
        let after = max(0, before + delta)
        if after == before { return 0 }
        if after == 0, let existing {
            marks.remove(at: existing)
        } else if let existing {
            marks[existing].amount = after
        } else {
            marks.append(DamageMark(id: UUID(), fromPlayer: opponent, commanderID: commander, amount: after))
        }
        players[targetIndex].damages = marks
        let lifeDelta = before - after
        players[targetIndex].life += lifeDelta
        if before < 21 && after >= 21 {
            knockOut(
                targetIndex,
                reason: "21 de dano de \(commanderName)",
                undo: UndoMark(
                    kind: .damage,
                    playerID: target,
                    fromPlayer: opponent,
                    commanderID: commander,
                    previousDamage: before,
                    previousTime: nil
                )
            )
        }
        return lifeDelta
    }

    mutating func concede(playerID: UUID) {
        guard !finished, let index = players.firstIndex(where: { $0.id == playerID }), !players[index].isEliminated else { return }
        knockOut(
            index,
            reason: "Desistiu",
            undo: UndoMark(
                kind: .concede,
                playerID: playerID,
                fromPlayer: nil,
                commanderID: nil,
                previousDamage: nil,
                previousTime: players[index].timeRemaining
            )
        )
    }

    mutating func tickClock() {
        guard !finished, timerEnabled, players.indices.contains(activeIndex) else { return }
        guard players.contains(where: { !$0.isEliminated }) else { return }
        if players[activeIndex].isEliminated {
            pass()
        }
        guard players.indices.contains(activeIndex), !players[activeIndex].isEliminated else { return }
        if players[activeIndex].timeRemaining > 0 {
            players[activeIndex].timeRemaining -= 1
        }
        if players[activeIndex].timeRemaining <= 0 {
            let playerID = players[activeIndex].id
            players[activeIndex].timeRemaining = 0
            knockOut(
                activeIndex,
                reason: "Tempo esgotado",
                undo: UndoMark(
                    kind: .time,
                    playerID: playerID,
                    fromPlayer: nil,
                    commanderID: nil,
                    previousDamage: nil,
                    previousTime: secondsPerPlayer
                )
            )
        }
    }

    mutating func knockOut(_ index: Int, reason: String, undo: UndoMark) {
        guard players.indices.contains(index), !players[index].isEliminated else { return }
        players[index].isEliminated = true
        players[index].eliminationReason = reason
        lastUndo = undo
        if activeIndex == index {
            pass()
        }
        let alive = players.filter { !$0.isEliminated }
        if alive.count <= 1 {
            finished = true
            autoFinished = true
            isDraw = alive.isEmpty
            winnerID = alive.first?.id
        }
    }

    mutating func rejoin(playerID: UUID) {
        guard !finished, let index = players.firstIndex(where: { $0.id == playerID }) else { return }
        players[index].isEliminated = false
        players[index].eliminationReason = nil
        if timerEnabled && players[index].timeRemaining == 0 {
            players[index].timeRemaining = secondsPerPlayer
        }
    }

    mutating func undoAutomaticFinish() {
        guard finished, autoFinished, let undo = lastUndo else { return }
        finished = false
        autoFinished = false
        isDraw = false
        winnerID = nil
        guard let index = players.firstIndex(where: { $0.id == undo.playerID }) else { return }
        players[index].isEliminated = false
        players[index].eliminationReason = nil
        switch undo.kind {
        case .damage:
            if let from = undo.fromPlayer, let commander = undo.commanderID, let previous = undo.previousDamage {
                let current = players[index].damage(from: from, commander: commander)
                players[index].life += current - previous
                if previous == 0 {
                    players[index].damages.removeAll { $0.fromPlayer == from && $0.commanderID == commander }
                } else if let mark = players[index].damages.firstIndex(where: { $0.fromPlayer == from && $0.commanderID == commander }) {
                    players[index].damages[mark].amount = previous
                }
            }
        case .time:
            players[index].timeRemaining = undo.previousTime ?? secondsPerPlayer
        case .concede:
            if let previous = undo.previousTime {
                players[index].timeRemaining = previous
            }
        }
    }

    func makeRecord() -> MatchRecord {
        let winner = players.first { $0.id == winnerID }
        return MatchRecord(
            id: UUID(),
            gameID: id,
            date: Date(),
            winnerName: isDraw ? nil : winner?.name,
            winnerCommander: isDraw ? nil : winner?.deckName,
            players: players.map {
                MatchPlayer(
                    name: $0.name,
                    commander: $0.deckName,
                    life: $0.life,
                    poison: $0.poison,
                    experience: $0.experience,
                    rad: $0.rad,
                    eliminated: $0.isEliminated,
                    eliminationReason: $0.eliminationReason
                )
            }
        )
    }

    private func commanderName(player: UUID, commander: UUID) -> String? {
        guard let owner = players.first(where: { $0.id == player }),
              let card = owner.commanders.first(where: { $0.id == commander }) else { return nil }
        let trimmed = card.name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "Comandante" : trimmed
    }
}

enum ClockFormat {
    static func string(from seconds: Int) -> String {
        let safe = max(0, seconds)
        let hours = safe / 3600
        let minutes = (safe % 3600) / 60
        let secs = safe % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }
}

enum MatchStats {
    static func decks(from history: [MatchRecord]) -> [DeckStat] {
        var rows: [String: DeckStat] = [:]
        for match in history {
            var seen = Set<String>()
            for player in match.players {
                let key = "\(player.name)|\(player.commander)"
                guard seen.insert(key).inserted else { continue }
                var row = rows[key] ?? DeckStat(name: player.name, commander: player.commander, wins: 0, games: 0)
                row.games += 1
                if match.interrupted != true && match.winnerName == player.name && match.winnerCommander == player.commander {
                    row.wins += 1
                }
                rows[key] = row
            }
        }
        return rows.values.sorted { lhs, rhs in
            if lhs.wins != rhs.wins { return lhs.wins > rhs.wins }
            if lhs.games != rhs.games { return lhs.games > rhs.games }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }
}

enum AppDate {
    static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}
