import Foundation

/// The result of one giveaway draw.
struct Draw: Codable, Equatable {
    private(set) var winners: [String]
    /// Backup winners, in the order they step in.
    private(set) var backups: [String]
    /// Winners who did not qualify and were replaced.
    private(set) var disqualified: [String] = []

    /// Draws winners and backups at random, with no person drawn twice.
    /// Returns nil when there are not enough entrants.
    init?(entrants: [String], winnerCount: Int, backupCount: Int) {
        guard winnerCount > 0, backupCount >= 0,
              entrants.count >= winnerCount + backupCount else { return nil }
        // shuffled() uses the system's secure random generator.
        let drawn = entrants.shuffled().prefix(winnerCount + backupCount)
        winners = Array(drawn.prefix(winnerCount))
        backups = Array(drawn.dropFirst(winnerCount))
    }

    /// Replaces a winner who does not qualify with the next backup.
    /// Does nothing when no backup is left.
    mutating func disqualify(_ winner: String) {
        guard let index = winners.firstIndex(of: winner), !backups.isEmpty else { return }
        winners[index] = backups.removeFirst()
        disqualified.append(winner)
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
