import WidgetKit
import SwiftUI

struct Entry: TimelineEntry { let date: Date; let charger: Int; let holder: Int }
struct Provider: TimelineProvider {
    func placeholder(in c: Context) -> Entry { Entry(date: .now, charger: 72, holder: 100) }
    func getSnapshot(in c: Context, completion: @escaping (Entry) -> Void) { completion(load()) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [load()], policy: .after(.now.addingTimeInterval(1800))))
    }
    func load() -> Entry {
        let d = UserDefaults(suiteName: "group.com.example.iqosremote")
        return Entry(date: .now, charger: d?.integer(forKey: "charger") ?? 0,
                     holder: d?.integer(forKey: "holder") ?? 0)
    }
}
struct IQOSWidgetView: View {
    let entry: Entry
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("IQOS").font(.headline)
            HStack { Text("充电盒"); Spacer(); Text("\(entry.charger)%").bold() }
            ProgressView(value: Double(entry.charger), total: 100).tint(.blue)
            HStack { Text("烟杆"); Spacer(); Text("\(entry.holder)%").bold() }
            ProgressView(value: Double(entry.holder), total: 100).tint(.green)
        }.padding()
    }
}
@main
struct IQOSWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "IQOSWidget", provider: Provider()) { IQOSWidgetView(entry: $0) }
            .configurationDisplayName("IQOS 电量")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
