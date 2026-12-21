import Foundation

/// The result of one giveaway draw.
struct Draw: Codable, Equatable {
    /// One prize: its winner and the backups who can take that winner's place.
    struct Place: Codable, Equatable {
        fileprivate(set) var winner: String
        /// In the order they step in.
        fileprivate(set) var backups: [String]
        /// People who won this place but did not qualify.
        fileprivate(set) var disqualified: [String] = []
    }

    static let backupsPerWinner = 2

    private(set) var places: [Place]
    /// True when the draw was made in test mode, where winners can be set by hand.
    /// The results must always show this.
    let isTest: Bool

    /// How many entrants a draw needs.
    static func entrantsNeeded(winnerCount: Int) -> Int {
        winnerCount * (1 + backupsPerWinner)
    }

    /// Draws each winner and their backups at random, with no person drawn twice.
    /// Returns nil when there are not enough entrants.
    init?(entrants: [String], winnerCount: Int) {
        self.init(entrants: entrants, winnerCount: winnerCount, presets: [:], isTest: false)
    }

    /// Makes a test draw. `presets` maps a place, counted from 0, to its winner,
    /// and everyone else is drawn at random.
    /// Returns nil when a preset is not an entrant or is used twice.
    static func test(entrants: [String], winnerCount: Int, presets: [Int: String]) -> Draw? {
        Draw(entrants: entrants, winnerCount: winnerCount, presets: presets, isTest: true)
    }

    private init?(entrants: [String], winnerCount: Int, presets: [Int: String], isTest: Bool) {
        let needed = Self.entrantsNeeded(winnerCount: winnerCount)
        guard winnerCount > 0, entrants.count >= needed else { return nil }
        let presetNames = Set(presets.values)
        guard presetNames.count == presets.count,
              presetNames.isSubset(of: entrants),
              presets.keys.allSatisfy({ (0..<winnerCount).contains($0) }) else { return nil }

        // shuffled() uses the system's secure random generator.
        var pool = entrants.filter { !presetNames.contains($0) }.shuffled()[...]
        let winners = (0..<winnerCount).map { presets[$0] ?? pool.removeFirst() }
        let drawn = winners + pool.prefix(needed - winnerCount)
        self.isTest = isTest
        // Winners come first, then every winner's first backup, then the second.
        places = (0..<winnerCount).map { index in
            Place(
                winner: drawn[index],
                backups: (1...Self.backupsPerWinner).map { drawn[index + $0 * winnerCount] }
            )
        }
    }

    /// Replaces a winner who does not qualify with that winner's next backup.
    /// Does nothing when the winner has no backup left.
    mutating func disqualify(_ winner: String) {
        guard let index = places.firstIndex(where: { $0.winner == winner }),
              !places[index].backups.isEmpty else { return }
        places[index].disqualified.append(winner)
        places[index].winner = places[index].backups.removeFirst()
    }

    /// Reads usernames separated by spaces, commas or new lines.
    /// Each person counts once, whatever the letter case or a leading "@".
    static func entrants(from text: String) -> [String] {
        var seen = Set<String>()
        return text
            .split { $0.isWhitespace || $0 == "," || $0 == ";" }
            .map { String($0.drop { $0 == "@" }).lowercased() }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }
}
