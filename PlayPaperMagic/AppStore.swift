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

@MainActor
final class AppStore: ObservableObject {
    @Published var settings: AppSettings
    @Published var players: [PlayerProfile]
    @Published var presets: [Preset]
    @Published var history: [MatchRecord]
    @Published var game: GameSession?
    @Published var showingGame = false

    private let fileURL: URL
    private var saveWork: DispatchWorkItem?
    private var ticksSinceSave = 0

    init() {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let directory = folder.appendingPathComponent("PlayPaperMagic", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("save.json")

        if let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode(SaveFile.self, from: data) {
            settings = saved.settings
            players = saved.players
            presets = saved.presets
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
    }

    static func defaultPresets() -> [Preset] {
        [
            Preset(id: UUID(), name: "Commander", playerCount: 4, startingLife: 40, planechase: false, secondsPerPlayer: 0),
            Preset(id: UUID(), name: "Commander a três", playerCount: 3, startingLife: 40, planechase: false, secondsPerPlayer: 0),
            Preset(id: UUID(), name: "Duelo", playerCount: 2, startingLife: 20, planechase: false, secondsPerPlayer: 0),
            Preset(id: UUID(), name: "Planechase", playerCount: 4, startingLife: 40, planechase: true, secondsPerPlayer: 0),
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

    func startGame(drafts: [SeatDraft], life: Int, seconds: Int, planechase: Bool) {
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
                damages: []
            )
        }
        game = GameSession(
            id: UUID(),
            players: players,
            activeIndex: 0,
            startingLife: life,
            secondsPerPlayer: seconds,
            planechase: planechase,
            planeName: "",
            lastRoll: nil,
            startedAt: Date(),
            finished: false,
            autoFinished: false,
            isDraw: false,
            winnerID: nil,
            lastUndo: nil
        )
        showingGame = true
        saveNow()
    }

    func clearGame() {
        game = nil
        showingGame = false
        saveNow()
    }

    func changeLife(playerID: UUID, delta: Int) {
        mutate { game in
            guard !game.finished, let index = game.players.firstIndex(where: { $0.id == playerID }) else { return }
            game.players[index].life += delta
        }
    }

    func setLife(playerID: UUID, value: Int) {
        mutate { game in
            guard !game.finished, let index = game.players.firstIndex(where: { $0.id == playerID }) else { return }
            game.players[index].life = value
        }
    }

    func setColor(playerID: UUID, hex: String) {
        mutate { game in
            guard let index = game.players.firstIndex(where: { $0.id == playerID }) else { return }
            game.players[index].colorHex = hex
        }
    }

    func setPoison(playerID: UUID, value: Int) {
        setCounter(playerID: playerID) { $0.poison = max(0, value) }
    }

    func setExperience(playerID: UUID, value: Int) {
        setCounter(playerID: playerID) { $0.experience = max(0, value) }
    }

    func setRad(playerID: UUID, value: Int) {
        setCounter(playerID: playerID) { $0.rad = max(0, value) }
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
                  game.players[index].commanders.count < 8 else { return }
            game.players[index].commanders.append(CommanderCard(id: UUID(), name: ""))
        }
    }

    func removeCommander(playerID: UUID, commanderID: UUID) {
        mutate { game in
            guard let index = game.players.firstIndex(where: { $0.id == playerID }),
                  game.players[index].commanders.count > 1 else { return }
            game.players[index].commanders.removeAll { $0.id == commanderID }
            for playerIndex in game.players.indices {
                game.players[playerIndex].damages.removeAll { $0.commanderID == commanderID }
            }
        }
    }

    func changeDamage(to target: UUID, from opponent: UUID, commander: UUID, delta: Int) {
        mutate { $0.changeDamage(to: target, from: opponent, commander: commander, delta: delta) }
    }

    func passPriority() {
        mutate { game in
            guard !game.finished else { return }
            game.pass()
        }
    }

    func concede(playerID: UUID) {
        mutate { $0.concede(playerID: playerID) }
    }

    func rejoin(playerID: UUID) {
        mutate { $0.rejoin(playerID: playerID) }
    }

    func rollPlane() {
        mutate { game in
            guard game.planechase, !game.finished else { return }
            game.rollPlane()
        }
    }

    func setPlaneName(_ name: String) {
        mutate { $0.planeName = name }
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
        saveNow()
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

    func clearHistory() {
        history = []
        saveNow()
    }

    var deckStats: [DeckStat] { MatchStats.decks(from: history) }

    private func setCounter(playerID: UUID, apply: (inout GamePlayer) -> Void) {
        mutate { game in
            guard let index = game.players.firstIndex(where: { $0.id == playerID }) else { return }
            apply(&game.players[index])
        }
    }

    private func mutate(_ body: (inout GameSession) -> Void) {
        guard var current = game else { return }
        let wasFinished = current.finished
        body(&current)
        commit(previousFinished: wasFinished, next: current, immediate: current.finished && !wasFinished)
    }

    private func commit(previousFinished: Bool, next: GameSession, immediate: Bool) {
        let next = next
        if next.finished && !previousFinished {
            history.insert(next.makeRecord(), at: 0)
            if history.count > 500 {
                history = Array(history.prefix(500))
            }
        }
        game = next
        if immediate {
            saveNow()
        } else {
            saveSoon()
        }
    }
}
