import Testing
@testable import WSAppCore

@MainActor
@Suite struct DebouncerTests {
    @Test func burstOfTriggersRunsActionOnce() async throws {
        var runs = 0
        let debouncer = Debouncer(delay: .milliseconds(80)) { runs += 1 }
        debouncer.trigger()
        debouncer.trigger()
        debouncer.trigger()
        try await Task.sleep(for: .milliseconds(300))
        #expect(runs == 1)
    }

    @Test func triggersFarApartRunTwice() async throws {
        var runs = 0
        let debouncer = Debouncer(delay: .milliseconds(30)) { runs += 1 }
        debouncer.trigger()
        try await Task.sleep(for: .milliseconds(200))
        debouncer.trigger()
        try await Task.sleep(for: .milliseconds(200))
        #expect(runs == 2)
    }

    @Test func nothingRunsBeforeTheDelay() async throws {
        var runs = 0
        let debouncer = Debouncer(delay: .milliseconds(500)) { runs += 1 }
        debouncer.trigger()
        try await Task.sleep(for: .milliseconds(50))
        #expect(runs == 0)
        debouncer.cancel()
    }
}
