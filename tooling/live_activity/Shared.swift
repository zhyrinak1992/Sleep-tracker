import Foundation
import ActivityKit
import AppIntents

@available(iOS 16.2, *)
struct SleepNightAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var events: Int
        var microphone: String
    }
    var sessionId: String
    var startedAt: Date
}

@available(iOS 17.0, *)
@MainActor
enum NightIntentRelay {
    #if SLEEP_TRACKER_APP
    static var handler: ((String, String) async throws -> Void)?
    #endif

    static func send(_ session: String, _ action: String) async throws {
        #if SLEEP_TRACKER_APP
        guard let handler else { throw NightIntentFailure.unavailable }
        try await handler(session, action)
        #else
        // LiveActivityIntent runs in the containing app, never in the extension.
        throw NightIntentFailure.unavailable
        #endif
    }
}

enum NightIntentFailure: LocalizedError {
    case unavailable
    case rejected(String)
    var errorDescription: String? {
        switch self {
        case .unavailable: return "Откройте Sleep Tracker для управления наблюдением."
        case .rejected(let text): return text
        }
    }
}

@available(iOS 17.0, *)
struct NightControlIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Управление ночным наблюдением"
    static var openAppWhenRun: Bool = false
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static var isDiscoverable: Bool = false
    @Parameter(title: "Сессия") var sessionId: String
    @Parameter(title: "Действие") var action: String
    init() {}
    init(sessionId: String, action: String) {
        self.sessionId = sessionId
        self.action = action
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        try await NightIntentRelay.send(sessionId, action)
        return .result()
    }
}
