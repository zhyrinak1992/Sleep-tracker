import AppIntents
import ActivityKit
import Flutter
import UIKit

@MainActor
final class SleepLiveActivityBridge {
    private static var retained: SleepLiveActivityBridge?
    private let channel: FlutterMethodChannel
    private var lastRequestedSession: String?

    private init(messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(name: "ru.sleeptracker/live_activity", binaryMessenger: messenger)
        channel.setMethodCallHandler { [weak self] call, result in
            Task { @MainActor in
                guard let self else { result(FlutterMethodNotImplemented); return }
                await self.handle(call, result)
            }
        }
        if #available(iOS 17.0, *) {
            NightIntentRelay.handler = { [weak self] session, action in
                guard let self else { throw NightIntentFailure.unavailable }
                try await self.control(session, action)
            }
        }
    }

    static func register(messenger: FlutterBinaryMessenger) {
        retained = SleepLiveActivityBridge(messenger: messenger)
    }

    private func control(_ session: String, _ action: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            channel.invokeMethod("control", arguments: ["sessionId": session, "action": action]) { response in
                if let error = response as? FlutterError {
                    continuation.resume(throwing: NightIntentFailure.rejected(error.message ?? "Откройте Sleep Tracker."))
                } else if (response as? Bool) == true {
                    continuation.resume(returning: ())
                } else {
                    continuation.resume(throwing: NightIntentFailure.unavailable)
                }
            }
        }
    }

    private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) async {
        if call.method == "supported" {
            if #available(iOS 16.2, *) { result(true) } else { result(false) }
            return
        }
        guard #available(iOS 16.2, *) else { result(nil); return }
        switch call.method {
        case "allowNew":
            lastRequestedSession = nil
            result(nil)
        case "end":
            for activity in Activity<SleepNightAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            lastRequestedSession = nil
            result(nil)
        case "sync":
            guard let args = call.arguments as? [String: Any],
                  let id = args["sessionId"] as? String,
                  let ms = args["startedAtMs"] as? NSNumber,
                  let events = args["events"] as? Int,
                  let microphone = args["microphone"] as? String else {
                result(FlutterError(code: "invalid", message: "Invalid activity snapshot", details: nil)); return
            }
            let state = SleepNightAttributes.ContentState(events: max(0, events), microphone: microphone)
            let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(75))
            let activities = Activity<SleepNightAttributes>.activities
            for activity in activities where activity.attributes.sessionId != id {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            if !ActivityAuthorizationInfo().areActivitiesEnabled {
                for activity in activities { await activity.end(nil, dismissalPolicy: .immediate) }
                result(nil); return
            }
            let matching = activities.filter { $0.attributes.sessionId == id &&
                ($0.activityState == .active || $0.activityState == .stale) }
            if let activity = matching.first {
                lastRequestedSession = id
                await activity.update(content)
                for duplicate in matching.dropFirst() {
                    await duplicate.end(nil, dismissalPolicy: .immediate)
                }
            } else if lastRequestedSession != id,
                      args["allowStart"] as? Bool == true,
                      UIApplication.shared.applicationState == .active {
                do {
                    _ = try Activity<SleepNightAttributes>.request(
                        attributes: SleepNightAttributes(sessionId: id,
                            startedAt: Date(timeIntervalSince1970: ms.doubleValue / 1000)),
                        content: content, pushType: nil)
                    lastRequestedSession = id
                } catch {
                    result(FlutterError(code: "activity_request", message: error.localizedDescription, details: nil)); return
                }
            }
            result(nil)
        default: result(FlutterMethodNotImplemented)
        }
    }
}


// Experimental Shortcuts action: the system must first open the containing
// app. It is not a guaranteed locked-screen/background microphone launch.
@available(iOS 17.0, *)
struct StartNightObservationIntent: AppIntent {
    static var title: LocalizedStringResource = "Начать ночное наблюдение"
    static var description = IntentDescription("Пробует запустить наблюдение Sleep Tracker в разрешённое ночное время.")
    static var openAppWhenRun: Bool = true
    static var authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult {
        try await NightIntentRelay.send("", "autoStart")
        return .result()
    }
}
