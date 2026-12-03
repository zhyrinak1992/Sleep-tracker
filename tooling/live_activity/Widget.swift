import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

private let lavender = Color(red: 0.83, green: 0.72, blue: 0.96)
private let mint = Color(red: 0.64, green: 0.87, blue: 0.78)
private let panel = Color(red: 0.18, green: 0.20, blue: 0.32)

@available(iOS 16.2, *)
struct SleepNightActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SleepNightAttributes.self) { context in
            // iOS may crop a Live Activity taller than 160pt.
            // Combine header and timer, keep separate facts and visible actions.
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: "moon.stars.fill").font(.caption).foregroundStyle(lavender)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Sleep Tracker").font(.caption.weight(.semibold))
                        Text("Ночное наблюдение").font(.system(size: 10)).foregroundStyle(lavender)
                    }.lineLimit(1).minimumScaleFactor(0.75)
                    Spacer(minLength: 4)
                    Text(context.attributes.startedAt, style: .timer)
                        .font(.system(size: 25, weight: .light, design: .rounded))
                        .monospacedDigit().foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.70)
                        .multilineTextAlignment(.trailing)
                }
                HStack(spacing: 5) {
                    Circle().fill(micColor(context)).frame(width: 7, height: 7)
                    Text(micLabel(context)).font(.caption.weight(.semibold))
                        .foregroundStyle(micColor(context)).lineLimit(1).minimumScaleFactor(0.65)
                }
                HStack(spacing: 6) {
                    metric("Начало", value: context.attributes.startedAt.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)), icon: "clock")
                    metric("Звуковые события", value: String(context.state.events), icon: "waveform")
                }
                if #available(iOS 17.0, *) {
                    HStack(spacing: 6) {
                        Button(intent: NightControlIntent(sessionId: context.attributes.sessionId,
                            action: context.state.microphone == "paused" ? "resume" : "pause")) {
                            Text(context.state.microphone == "paused" ? "Продолжить" : "Пауза")
                                .font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                                .frame(maxWidth: .infinity).frame(height: 34)
                                .background(lavender.opacity(0.17), in: RoundedRectangle(cornerRadius: 10))
                                .foregroundStyle(lavender)
                        }.buttonStyle(.plain)
                        .disabled(context.isStale || context.state.microphone == "unknown")
                        Button(intent: NightControlIntent(sessionId: context.attributes.sessionId, action: "finish")) {
                            Text("Завершить").font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                                .frame(maxWidth: .infinity).frame(height: 34)
                                .background(lavender, in: RoundedRectangle(cornerRadius: 10))
                                .foregroundStyle(panel)
                        }.buttonStyle(.plain)
                        .disabled(context.isStale)
                    }
                } else {
                    Text("Управление — в Sleep Tracker").font(.caption2).foregroundStyle(lavender)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .activityBackgroundTint(panel)
            .activitySystemActionForegroundColor(lavender)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "moon.stars.fill").foregroundStyle(lavender)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    micIcon(context)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.startedAt, style: .timer)
                        .font(.title2.monospacedDigit()).foregroundStyle(lavender)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 4) {
                        Text(micLabel(context)).font(.caption).foregroundStyle(micColor(context))
                        Text("Звуковые события: \(context.state.events)").font(.caption)
                    }
                }
            } compactLeading: {
                Image(systemName: "moon.stars.fill").foregroundStyle(lavender)
            } compactTrailing: {
                HStack(spacing: 3) {
                    Text(context.attributes.startedAt, style: .timer).monospacedDigit()
                        .font(.caption2).foregroundStyle(lavender).frame(maxWidth: 56)
                    micIcon(context).font(.caption2)
                }
            } minimal: {
                Image(systemName: "moon.stars.fill").foregroundStyle(lavender)
            }
            .keylineTint(lavender)
        }
    }

    private func metric(_ label: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon).foregroundStyle(lavender)
                Text(label).lineLimit(1).minimumScaleFactor(0.65)
            }.font(.caption2).foregroundStyle(lavender)
            Text(value).font(.system(size: 19, weight: .medium)).monospacedDigit().foregroundStyle(.white).lineLimit(1)
        }
        .padding(.horizontal, 8).padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 13))
    }
    private func micLabel(_ context: ActivityViewContext<SleepNightAttributes>) -> String {
        if context.isStale { return "Состояние микрофона не подтверждено" }
        switch context.state.microphone {
        case "active": return "Микрофон активен"
        case "paused": return "Микрофон на паузе"
        default: return "Нет подтверждения записи"
        }
    }
    private func micColor(_ context: ActivityViewContext<SleepNightAttributes>) -> Color {
        !context.isStale && context.state.microphone == "active" ? mint : lavender
    }
    private func micIcon(_ context: ActivityViewContext<SleepNightAttributes>) -> some View {
        Image(systemName: !context.isStale && context.state.microphone == "active" ? "waveform" : "mic.slash")
            .foregroundStyle(micColor(context))
    }
}

@main
struct SleepNightWidgets: WidgetBundle {
    var body: some Widget {
        SleepNightActivity()
    }
}
