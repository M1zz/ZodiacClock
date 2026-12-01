import SwiftUI
import WatchConnectivity
import WidgetKit

@main
struct ZodiacWatchApp: App {
    @StateObject private var sync = PhoneSync()

    var body: some Scene {
        WindowGroup {
            WatchContentView(sync: sync)
        }
    }
}

/// Receives the routine list from the iPhone app and keeps a copy for the watch and its complications.
final class PhoneSync: NSObject, ObservableObject, WCSessionDelegate {
    @Published var routines: [Routine] = RoutineStorage.load()

    override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        apply(session.receivedApplicationContext)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        apply(applicationContext)
    }

    private func apply(_ context: [String: Any]) {
        guard let data = context["routines"] as? Data, let list = RoutineStorage.decode(data) else { return }
        DispatchQueue.main.async {
            self.routines = list
            RoutineStorage.save(list)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
