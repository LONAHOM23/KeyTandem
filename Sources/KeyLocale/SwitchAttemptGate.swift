// Tracks one app transition so completed switches cannot override later manual changes.
struct SwitchAttemptGate {
    private(set) var currentGeneration = 0
    private var completedGeneration: Int?

    mutating func begin() -> Int {
        currentGeneration += 1
        completedGeneration = nil
        return currentGeneration
    }

    func allows(_ generation: Int) -> Bool {
        generation == currentGeneration && completedGeneration != generation
    }

    mutating func complete(_ generation: Int) {
        guard generation == currentGeneration else { return }
        completedGeneration = generation
    }
}
