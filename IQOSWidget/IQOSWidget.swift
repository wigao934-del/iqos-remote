import WidgetKit
import SwiftUI
import ActivityKit

struct IQOSEntry: TimelineEntry {
    let date: Date
    let charger: Int; let holder: Int; let today: Int; let goal: Int; let week: Int
    let name: String; let flavor: String
}

struct IQOSProvider: TimelineProvider {
    func placeholder(in context: Context) -> IQOSEntry {
        IQOSEntry(date: Date(), charger: 72, holder: 100, today: 8, goal: 12, week: 84, name: "IQOS", flavor: "淡薄荷")
    }
    func getSnapshot(in context: Context, completion: @escaping (IQOSEntry) -> Void) { completion(load()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<IQOSEntry>) -> Void) {
        completion(Timeline(entries: [load()], policy: .after(Date().addingTimeInterval(1800))))
    }
    func load() -> IQOSEntry {
        let d = UserDefaults(suiteName: "group.com.example.iqosremote")
        return IQOSEntry(date: Date(),
            charger: d?.integer(forKey: "charger") ?? 0,
            holder: d?.integer(forKey: "holder") ?? 0,
            today: d?.integer(forKey: "today") ?? 0,
            goal: max(d?.integer(forKey: "goal") ?? 12, 1),
            week: d?.integer(forKey: "week") ?? 0,
            name: d?.string(forKey: "name") ?? "IQOS",
            flavor: d?.string(forKey: "flavor") ?? "")
    }
}

struct RingView: View {
    let pct: Int
    var body: some View {
        ZStack {
            Circle().stroke(Color.blue.opacity(0.15), lineWidth: 8)
            Circle().trim(from: 0, to: CGFloat(pct) / 100)
                .stroke(Color.blue, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(pct)%").font(.system(size: 17, weight: .light)).foregroundStyle(.black)
        }.frame(width: 74, height: 74)
    }
}

struct IQOSWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: IQOSEntry
    var body: some View {
        if family == .systemSmall {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name).font(.caption).foregroundStyle(Color.black.opacity(0.5))
                Text("\(entry.charger)%").font(.system(size: 34, weight: .light)).foregroundStyle(.black)
                Text("充电盒 · 烟杆\(entry.holder)%").font(.caption2).foregroundStyle(Color.black.opacity(0.5))
                Text("今日 \(entry.today)/\(entry.goal)根").font(.caption2).foregroundStyle(Color.black.opacity(0.5))
                Text("本周 \(entry.week)根").font(.caption2).foregroundStyle(Color.black.opacity(0.5))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(entry.name) · \(entry.flavor)").font(.caption).foregroundStyle(Color.black.opacity(0.5))
                    Text("\(entry.today) / \(entry.goal)根").font(.system(size: 30, weight: .light)).foregroundStyle(.black)
                    Text("本周\(entry.week)根 · 烟杆\(entry.holder)%").font(.caption2).foregroundStyle(Color.black.opacity(0.5))
                }
                Spacer()
                RingView(pct: entry.charger)
            }
        }
    }
}

struct IQOSWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "IQOSWidget", provider: IQOSProvider()) { entry in
            IQOSWidgetEntryView(entry: entry)
                .containerBackground(.white, for: .widget)
        }
        .configurationDisplayName("IQOS")
        .description("电量和今日根数")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Live Activity (must match app attributes)

struct IQOSActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endDate: Date
        var holderBattery: Int
        var todayCount: Int
    }
    var deviceName: String
}

struct IQOSLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: IQOSActivityAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(context.attributes.deviceName) 使用中").fontWeight(.semibold)
                    Spacer()
                    Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                        .font(.title3.weight(.light)).foregroundStyle(.cyan)
                        .multilineTextAlignment(.trailing).frame(width: 70)
                }
                ProgressView(timerInterval: Date()...context.state.endDate, countsDown: false)
                    .tint(.cyan)
                Text("烟杆 \(context.state.holderBattery)% · 今日第\(context.state.todayCount)根")
                    .font(.caption).foregroundStyle(Color.black.opacity(0.5))
            }
            .padding()
            .activityBackgroundTint(Color.black.opacity(0.85))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text(context.attributes.deviceName) }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                        .foregroundStyle(.cyan).frame(width: 60)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("烟杆 \(context.state.holderBattery)% · 今日第\(context.state.todayCount)根")
                        .font(.caption).foregroundStyle(Color.black.opacity(0.5))
                }
            } compactLeading: {
                Text(context.attributes.deviceName).font(.caption)
            } compactTrailing: {
                Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                    .foregroundStyle(.cyan).frame(width: 44)
            } minimal: {
                Text(timerInterval: Date()...context.state.endDate, countsDown: true)
                    .foregroundStyle(.cyan).font(.caption2)
            }
        }
    }
}
