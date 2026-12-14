/// Coalesces bursts of OS network events (SSID, BSSID, route, DNS changes arrive together)
/// into a single action after things settle.
@MainActor
public final class Debouncer {
    private let delay: Duration
    private let action: @MainActor () -> Void
    private var pending: Task<Void, Never>?

    public init(delay: Duration, action: @escaping @MainActor () -> Void) {
        self.delay = delay
        self.action = action
    }

    public func trigger() {
        pending?.cancel()
        pending = Task { [delay, action] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            action()
        }
    }

    public func cancel() {
        pending?.cancel()
        pending = nil
    }
}
