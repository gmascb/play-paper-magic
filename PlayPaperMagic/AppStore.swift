import Foundation
import Combine

struct SaveFile: Codable {
    var settings: AppSettings
    var players: [PlayerProfile]
    var presets: [Preset]
    var history: [MatchRecord]
    var game: GameSession?
}

struct SeatDraft: Identifiable, Equatable {
    var id = UUID()
    var name: String
    var commander: String
    var partner: String
}

enum AppTab: Hashable {
    case home
    case settings
    case results
    case play
}

struct LifePulse: Equatable {
    var delta: Int
    var token: UUID
    var updated: Date
    var eventID: UUID?
}

@MainActor
final class AppStore: ObservableObject {
    @Published var settings: AppSettings
    @Published var players: [PlayerProfile]
    @Published var presets: [Preset]
    @Published var history: [MatchRecord]
    @Published var game: GameSession?
    @Published var tab: AppTab = .home
    @Published var lifePulses: [UUID: LifePulse] = [:]

    private let fileURL: URL
    private var saveWork: DispatchWorkItem?
    private var ticksSinceSave = 0
    private var skippedResultID: UUID?

    init() {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let directory = folder.appendingPathComponent("PlayPaperMagic", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("save.json")

        var droppedPlanechasePreset = false
        if let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode(SaveFile.self, from: data) {
            settings = saved.settings
            players = saved.players
            let keptPresets = saved.presets.filter {
                $0.name.compare("Planechase", options: .caseInsensitive) != .orderedSame
            }
            presets = keptPresets
            droppedPlanechasePreset = keptPresets.count != saved.presets.count
            history = saved.history
            game = saved.game
        } else {
            settings = .standard
            players = []
            presets = AppStore.defaultPresets()
            history = []
            game = nil
            if FileManager.default.fileExists(atPath: fileURL.path) {
                let broken = fileURL.deletingPathExtension().appendingPathExtension("bad.json")
                try? FileManager.default.removeItem(at: broken)
                try? FileManager.default.moveItem(at: fileURL, to: broken)
            }
        }
        let seated = min(TableLayout.maximumPlayers, max(TableLayout.minimumPlayers, settings.playerCount))
        if settings.playerCount != seated {
            settings.playerCount = seated
            droppedPlanechasePreset = true
        }
        if settings.appliedClockDefault != true {
            if settings.secondsPerPlayer == 0 {
                settings.secondsPerPlayer = 15 * 60
            }
            for index in presets.indices where presets[index].secondsPerPlayer == 0 {
                presets[index].secondsPerPlayer = 15 * 60
            }
            settings.appliedClockDefault = true
            droppedPlanechasePreset = true
        }
        if droppedPlanechasePreset { saveNow() }
    }

    static func defaultPresets() -> [Preset] {
        [
            Preset(id: UUID(), name: "Commander", playerCount: 4, startingLife: 40, secondsPerPlayer: 15 * 60, bonusSeconds: 0),
            Preset(id: UUID(), name: "Commander a trois", playerCount: 3, startingLife: 40, secondsPerPlayer: 15 * 60, bonusSeconds: 0),
            Preset(id: UUID(), name: "Brawl", playerCount: 2, startingLife: 25, secondsPerPlayer: 15 * 60, bonusSeconds: 0),
            Preset(id: UUID(), name: "Standard", playerCount: 2, startingLife: 20, secondsPerPlayer: 15 * 60, bonusSeconds: 0),
        ]
    }

    func saveSoon() {
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.saveNow()
        }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    func saveNow() {
        saveWork?.cancel()
        let file = SaveFile(settings: settings, players: players, presets: presets, history: history, game: game)
        guard let data = try? JSONEncoder().encode(file) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    func addPlayer() {
        players.append(PlayerProfile(id: UUID(), name: "", commander: ""))
        saveSoon()
    }

    func deletePlayers(at offsets: IndexSet) {
        players.remove(atOffsets: offsets)
        saveSoon()
    }

    func deletePlayer(id: UUID) {
        players.removeAll { $0.id == id }
        saveSoon()
    }

    func updatePlayer(id: UUID, name: String? = nil, commander: String? = nil) {
        guard let index = players.firstIndex(where: { $0.id == id }) else { return }
        if let name { players[index].name = name }
        if let commander { players[index].commander = commander }
        saveSoon()
    }

    func addPreset(name: String, from source: AppSettings) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        presets.append(source.asPreset(name: trimmed))
        saveSoon()
    }

    func deletePreset(id: UUID) {
        presets.removeAll { $0.id == id }
        saveSoon()
    }

    func remember(drafts: [SeatDraft]) {
        for draft in drafts {
            let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            let commander = draft.commander.trimmingCharacters(in: .whitespacesAndNewlines)
            if let index = players.firstIndex(where: { $0.name.compare(name, options: .caseInsensitive) == .orderedSame }) {
                if !commander.isEmpty { players[index].commander = commander }
            } else {
                players.append(PlayerProfile(id: UUID(), name: name, commander: commander))
            }
        }
        saveSoon()
    }

    func startGame(drafts: [SeatDraft], life: Int, seconds: Int, bonus: Int) {
        let players = drafts.enumerated().map { index, draft -> GamePlayer in
            let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let commander = draft.commander.trimmingCharacters(in: .whitespacesAndNewlines)
            let partner = draft.partner.trimmingCharacters(in: .whitespacesAndNewlines)
            var cards = [CommanderCard(id: UUID(), name: commander.isEmpty ? "Comandante" : commander)]
            if !partner.isEmpty {
                cards.append(CommanderCard(id: UUID(), name: partner))
            }
            return GamePlayer(
                id: UUID(),
                name: name.isEmpty ? "Jogador \(index + 1)" : name,
                commanders: cards,
                life: life,
                poison: 0,
                experience: 0,
                rad: 0,
                colorHex: Mats.color(for: index),
                isEliminated: false,
                eliminationReason: nil,
                timeRemaining: seconds,
                damages: [],
                quarterTurns: nil
            )
        }
        game = GameSession(
            id: UUID(),
            players: players,
            activeIndex: 0,
            startingLife: life,
            secondsPerPlayer: seconds,
            bonusSeconds: max(0, bonus),
            lifeLog: [],
            startedAt: Date(),
            finished: false,
            autoFinished: false,
            isDraw: false,
            winnerID: nil,
            lastUndo: nil
        )
        tab = .play
        lifePulses = [:]
        saveNow()
    }

    func clearGame() {
        game = nil
        lifePulses = [:]
        saveNow()
    }

    func changeLife(playerID: UUID, delta: Int) {
        applyLifeChange(playerID: playerID, delta: delta)
    }

    func setLife(playerID: UUID, value: Int) {
        guard let current = game?.players.first(where: { $0.id == playerID })?.life else { return }
        applyLifeChange(playerID: playerID, delta: value - current)
    }

    func clearLifePulse(playerID: UUID, token: UUID) {
        guard lifePulses[playerID]?.token == token else { return }
        lifePulses[playerID] = nil
    }

    private func applyLifeChange(playerID: UUID, delta: Int) {
        guard delta != 0 else { return }
        let now = Date()
        var burst = 0
        var applied = false
        mutate { game in
            guard !game.finished, let index = game.players.firstIndex(where: { $0.id == playerID }) else { return }
            applied = true
            game.players[index].life += delta
            var log = game.lifeLog ?? []
            burst = recordChange(
                in: &log,
                player: game.players[index],
                kind: .life,
                delta: delta,
                after: game.players[index].life,
                now: now
            )
            game.lifeLog = log
        }
        guard applied else { return }
        if burst == 0 {
            lifePulses[playerID] = nil
        } else {
            lifePulses[playerID] = LifePulse(delta: burst, token: UUID(), updated: now, eventID: nil)
        }
    }

    func rotateSeat(playerID: UUID) {
        mutate { game in
            guard let index = game.players.firstIndex(where: { $0.id == playerID }) else { return }
            let slots = TableLayout.slots(for: game.players.count)
            let fallback = slots.indices.contains(index) ? TableLayout.defaultQuarterTurns(row: slots[index].row) : 0
            let current = game.players[index].quarterTurns ?? fallback
            game.players[index].quarterTurns = (current + 1) % 4
        }
    }

    func setColor(playerID: UUID, hex: String) {
        mutate { game in
            guard let index = game.players.firstIndex(where: { $0.id == playerID }) else { return }
            game.players[index].colorHex = hex
        }
    }

    func setPlayerName(playerID: UUID, name: String) {
        mutate { game in
            guard let index = game.players.firstIndex(where: { $0.id == playerID }) else { return }
            game.players[index].name = name
        }
    }

    func setPoison(playerID: UUID, value: Int) {
        changeCounter(playerID: playerID, kind: .poison, value: max(0, value)) { $0.poison = $1 }
    }

    func setExperience(playerID: UUID, value: Int) {
        changeCounter(playerID: playerID, kind: .experience, value: max(0, value)) { $0.experience = $1 }
    }

    func setRad(playerID: UUID, value: Int) {
        changeCounter(playerID: playerID, kind: .rad, value: max(0, value)) { $0.rad = $1 }
    }

    private func changeCounter(playerID: UUID, kind: MoveKind, value: Int, write: (inout GamePlayer, Int) -> Void) {
        let now = Date()
        mutate { game in
            guard !game.finished, let index = game.players.firstIndex(where: { $0.id == playerID }) else { return }
            let before: Int
            switch kind {
            case .poison: before = game.players[index].poison
            case .experience: before = game.players[index].experience
            case .rad: before = game.players[index].rad
            case .life: before = game.players[index].life
            }
            let delta = value - before
            guard delta != 0 else { return }
            write(&game.players[index], value)
            var log = game.lifeLog ?? []
            _ = recordChange(
                in: &log,
                player: game.players[index],
                kind: kind,
                delta: delta,
                after: value,
                now: now
            )
            game.lifeLog = log
        }
    }

    private func recordChange(in log: inout [LifeEvent], player: GamePlayer, kind: MoveKind, delta: Int, after: Int, now: Date) -> Int {
        if let last = log.indices.last,
           log[last].playerID == player.id,
           (log[last].kind ?? .life) == kind,
           now.timeIntervalSince(log[last].date) < 5 {
            let next = log[last].delta + delta
            if next == 0 {
                log.remove(at: last)
                return 0
            }
            log[last].delta = next
            log[last].lifeAfter = after
            log[last].playerName = player.name
            log[last].date = now
            log[last].kind = kind
            return next
        }
        log.append(LifeEvent(
            id: UUID(),
            date: now,
            playerID: player.id,
            playerName: player.name,
            delta: delta,
            lifeAfter: after,
            kind: kind
        ))
        return delta
    }

    func setCommanderName(playerID: UUID, commanderID: UUID, name: String) {
        mutate { game in
            guard let index = game.players.firstIndex(where: { $0.id == playerID }),
                  let card = game.players[index].commanders.firstIndex(where: { $0.id == commanderID }) else { return }
            game.players[index].commanders[card].name = name
        }
    }

    func addCommander(playerID: UUID) {
        mutate { game in
            guard let index = game.players.firstIndex(where: { $0.id == playerID }),
                  game.players[index].commanders.count < 2 else { return }
            game.players[index].commanders.append(CommanderCard(id: UUID(), name: ""))
        }
    }

    func removeCommander(playerID: UUID, commanderID: UUID) {
        mutate { game in
            guard let index = game.players.firstIndex(where: { $0.id == playerID }),
                  game.players[index].commanders.count > 1 else { return }
            game.players[index].commanders.removeAll { $0.id == commanderID }
            for playerIndex in game.players.indices {
                let dealt = game.players[playerIndex].damages
                    .filter { $0.commanderID == commanderID }
                    .reduce(0) { $0 + $1.amount }
                if dealt > 0 {
                    game.players[playerIndex].life += dealt
                }
                game.players[playerIndex].damages.removeAll { $0.commanderID == commanderID }
            }
        }
    }

    func changeDamage(to target: UUID, from opponent: UUID, commander: UUID, delta: Int) {
        let now = Date()
        var burst = 0
        var applied = false
        mutate { game in
            let lifeDelta = game.changeDamage(to: target, from: opponent, commander: commander, delta: delta)
            guard lifeDelta != 0, let index = game.players.firstIndex(where: { $0.id == target }) else { return }
            applied = true
            var log = game.lifeLog ?? []
            burst = recordChange(
                in: &log,
                player: game.players[index],
                kind: .life,
                delta: lifeDelta,
                after: game.players[index].life,
                now: now
            )
            game.lifeLog = log
        }
        guard applied else { return }
        if burst == 0 {
            lifePulses[target] = nil
        } else {
            lifePulses[target] = LifePulse(delta: burst, token: UUID(), updated: now, eventID: nil)
        }
    }

    func passPriority() {
        mutate { game in
            guard !game.finished else { return }
            let bonus = game.bonusSeconds ?? 0
            if game.timerEnabled, bonus > 0, game.players.indices.contains(game.activeIndex), !game.players[game.activeIndex].isEliminated {
                game.players[game.activeIndex].timeRemaining += bonus
            }
            game.pass()
        }
    }

    func concede(playerID: UUID) {
        mutate { $0.concede(playerID: playerID) }
    }

    func rejoin(playerID: UUID) {
        mutate { $0.rejoin(playerID: playerID) }
    }

    func restart(saveCurrent: Bool) {
        guard var current = game else { return }
        if saveCurrent {
            var record = current.makeRecord()
            record.interrupted = true
            record.winnerName = nil
            record.winnerCommander = nil
            history.insert(record, at: 0)
            if history.count > 500 {
                history = Array(history.prefix(500))
            }
        }
        for index in current.players.indices {
            current.players[index].life = current.startingLife
            current.players[index].poison = 0
            current.players[index].experience = 0
            current.players[index].rad = 0
            current.players[index].isEliminated = false
            current.players[index].eliminationReason = nil
            current.players[index].timeRemaining = current.secondsPerPlayer
            current.players[index].damages = []
        }
        current.id = UUID()
        current.activeIndex = 0
        current.lifeLog = []
        current.startedAt = Date()
        current.finished = false
        current.autoFinished = false
        current.isDraw = false
        current.winnerID = nil
        current.lastUndo = nil
        game = current
        lifePulses = [:]
        skippedResultID = nil
        saveNow()
    }

    func endManually(winnerID: UUID?) {
        mutate { game in
            guard !game.finished else { return }
            game.finished = true
            game.autoFinished = false
            game.winnerID = winnerID
            game.isDraw = winnerID == nil
        }
    }

    func undoFinish() {
        guard var current = game, current.finished else { return }
        let gameID = current.id
        if current.autoFinished {
            current.undoAutomaticFinish()
        } else {
            current.finished = false
            current.winnerID = nil
            current.isDraw = false
        }
        game = current
        history.removeAll { $0.gameID == gameID }
        skippedResultID = nil
        saveNow()
    }

    func recordResult() {
        guard let game, game.finished else { return }
        guard !history.contains(where: { $0.gameID == game.id }) else { return }
        history.insert(game.makeRecord(), at: 0)
        if history.count > 500 {
            history = Array(history.prefix(500))
        }
        saveNow()
    }

    func hasRecordedResult(gameID: UUID) -> Bool {
        history.contains { $0.gameID == gameID }
    }

    func shouldOfferResult(gameID: UUID) -> Bool {
        skippedResultID != gameID && !hasRecordedResult(gameID: gameID)
    }

    func skipResult() {
        skippedResultID = game?.id
    }

    func tick() {
        guard let previous = game, !previous.finished else { return }
        var next = previous
        next.tickClock()
        guard next != previous else { return }
        ticksSinceSave += 1
        let ended = next.finished && !previous.finished
        commit(previousFinished: previous.finished, next: next, immediate: ended || ticksSinceSave >= 5)
        if ended || ticksSinceSave >= 5 { ticksSinceSave = 0 }
    }

    func deleteMatch(id: UUID) {
        history.removeAll { $0.id == id }
        saveNow()
    }

    func clearHistory() {
        history = []
        saveNow()
    }

    var deckStats: [DeckStat] { MatchStats.decks(from: history) }

    private func mutate(_ body: (inout GameSession) -> Void) {
        guard var current = game else { return }
        let wasFinished = current.finished
        body(&current)
        commit(previousFinished: wasFinished, next: current, immediate: current.finished && !wasFinished)
    }

    private func commit(previousFinished: Bool, next: GameSession, immediate: Bool) {
        let next = next
        game = next
        if immediate {
            saveNow()
        } else {
            saveSoon()
        }
    }
}
