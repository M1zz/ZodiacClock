import Foundation
import WatchConnectivity

/// Sends the routine list to the watch app whenever it changes.
final class WatchSync: NSObject, WCSessionDelegate {
    static let shared = WatchSync()

    /// Held until the session is ready.
    private var pending: [Routine]?

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ routines: [Routine]) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else {
            pending = routines
            return
        }
        guard let data = RoutineStorage.encode(routines) else { return }
        try? session.updateApplicationContext(["routines": data])
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async {
            if let pending = self.pending {
                self.pending = nil
                self.send(pending)
            }
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        WCSession.default.activate()
    }
}
