//  Views.swift — Ka redesign v2: Apple Weather glass

import SwiftUI
import UserNotifications
import CoreLocation
import AppIntents
import WidgetKit
import ActivityKit
import UIKit

@main
struct IQOSRemoteApp: App {
    @State private var manager = IQOSManager.shared
    var body: some Scene {
        WindowGroup {
            RootView().environment(manager)
                .preferredColorScheme(.light)
        }
    }
}

// MARK: - Theme

enum Theme {
    static let bg = Color(red: 0.93, green: 0.96, blue: 0.98)
    static var sky: LinearGradient {
        LinearGradient(colors: [Color(red:0.94,green:0.96,blue:0.98),
                                Color(red:0.89,green:0.93,blue:0.97),
                                Color(red:0.86,green:0.91,blue:0.96)],
                       startPoint: .top, endPoint: .bottom)
    }
    static let card = Color.white.opacity(0.55)
    static let cardStroke = Color.white.opacity(0.75)
    static let gold = Color(red: 0.04, green: 0.52, blue: 1.0)
    static let goldLight = Color(red: 0.35, green: 0.70, blue: 1.0)
    static let text = Color(red: 0.11, green: 0.11, blue: 0.12)
    static let sub = Color.black.opacity(0.5)
    static let green = Color(red: 0.19, green: 0.82, blue: 0.35)
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Theme.cardStroke, lineWidth: 1))
    }
}

struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .tracking(1.2)
            .foregroundStyle(Theme.sub)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
    }
}

struct BatteryRing: View {
    let percent: Int?
    let label: String
    var size: CGFloat = 132

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().stroke(Color.black.opacity(0.08), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: CGFloat(percent ?? 0) / 100)
                    .stroke(
                        AngularGradient(colors: [Theme.gold, Theme.goldLight, Theme.gold],
                                        center: .center),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.8), value: percent)
                VStack(spacing: 0) {
                    Text(percent.map { "\($0)" } ?? "--")
                        .font(.system(size: 44, weight: .thin, design: .default))
                        .foregroundStyle(Theme.text)
                    Text("%").font(.caption.weight(.semibold)).foregroundStyle(Theme.sub)
                }
            }
            .frame(width: size, height: size)
            Text(label).font(.subheadline.weight(.medium)).foregroundStyle(Theme.sub)
        }
    }
}

// MARK: - Root

struct RootView: View {
    @Environment(IQOSManager.self) private var m
    var body: some View {
        TabView {
            DeviceView().tabItem { Label("设备", systemImage: "dot.radiowaves.left.and.right") }
            SettingsView().tabItem { Label("控制", systemImage: "slider.horizontal.3") }
            DataView().tabItem { Label("数据", systemImage: "chart.bar.fill") }
        }
        .tint(Theme.gold)
    }
}

// MARK: - Device tab

struct DeviceView: View {
    @Environment(IQOSManager.self) private var m

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    header
                    if m.state == .ready {
                        batteryCard
                        statsRow
                        HistoryCard(puffCount: m.puffCount)
                        CleaningCard(puffCount: m.puffCount)
                        quickActions
                        deviceInfo
                        countersCard
                    } else if m.chargerBattery != nil {
                        batteryCard
                        statsRow
                        HistoryCard(puffCount: m.puffCount)
                        CleaningCard(puffCount: m.puffCount)
                    } else {
                        connectCard
                        if m.state == .scanning || !m.found.isEmpty {
                            foundCard
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
            }
            .background(Theme.sky)
            .navigationBarHidden(true)
            .refreshable { if m.state == .ready { await m.refreshAll() } }
            .onChange(of: m.chargerBattery) { _, v in
                if let v, v < 20 { Notifier.lowBattery(v) }
                let d = UserDefaults(suiteName: "group.com.example.iqosremote")
                d?.set(v ?? 0, forKey: "charger")
                d?.set(m.holderBattery ?? 0, forKey: "holder")
                WidgetCenter.shared.reloadAllTimelines()
                m.saveCache()
            }
            .onChange(of: m.state) { _, v in
                if v == .ready {
                    LocationSaver.save(); m.saveCache()
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    AppStore.shared.onConnected(m)
                }
            }
            .onChange(of: m.puffCount) { old, new in
                m.saveCache(); AppStore.shared.syncWidget(m); AppStore.shared.checkGoal(m)
                if let old, let new, new > old {
                    LiveActivityManager.shared.startIfNeeded(name: AppStore.shared.deviceName,
                        holder: m.holderBattery, today: AppStore.shared.todayCount())
                }
            }
            .onChange(of: m.holderBattery) { _, _ in AppStore.shared.syncWidget(m) }
        }
    }

    var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text(AppStore.shared.deviceName).font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.text)
                HStack(spacing: 6) {
                    Circle().fill(statusColor).frame(width: 8, height: 8)
                    Text(statusText).font(.subheadline).foregroundStyle(Theme.sub)
                }
            }
            Spacer()
            if m.busy { ProgressView().tint(Theme.gold) }
            if m.state == .ready {
                Button { Task { await m.refreshAll() } } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.body.weight(.semibold)).foregroundStyle(Theme.gold)
                        .frame(width: 42, height: 42)
                        .background(Theme.card, in: Circle())
                        .overlay(Circle().stroke(Theme.cardStroke, lineWidth: 1))
                }
            }
        }
        .padding(.top, 12)
    }

    var statusText: String {
        switch m.state {
        case .bluetoothOff: "蓝牙未开启"
        case .idle: m.chargerBattery != nil ? "\(m.model.rawValue) · 上次连接" : (m.savedID != nil && m.autoReconnect ? "等待已保存设备…" : "未连接")
        case .scanning: "正在搜索…"
        case .connecting: "正在连接 \(m.deviceName ?? "")…"
        case .discovering: "正在读取服务…"
        case .ready: "\(m.model.rawValue) · 已连接"
        }
    }

    var statusColor: Color {
        switch m.state {
        case .ready: Theme.green
        case .connecting, .discovering, .scanning: Theme.gold
        default: .gray
        }
    }

    var batteryCard: some View {
        Card {
            HStack(alignment: .top) {
                Spacer()
                BatteryRing(percent: m.chargerBattery, label: "充电盒")
                Spacer()
                if m.model.hasHolder {
                    BatteryRing(percent: m.holderBattery, label: "烟杆")
                    Spacer()
                }
            }
            .padding(.vertical, 6)
            VStack(spacing: 12) {
                batteryBar("充电盒", m.chargerBattery, Theme.gold)
                if m.model.hasHolder { batteryBar("烟杆", m.holderBattery, Theme.green) }
            }
            .padding(.top, 10)
        }
    }

    func batteryBar(_ label: String, _ v: Int?, _ color: Color) -> some View {
        VStack(spacing: 6) {
            HStack { Text(label); Spacer(); Text(v.map { "\($0)%" } ?? "--") }
                .font(.caption).foregroundStyle(Theme.sub)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.08))
                    Capsule().fill(color)
                        .frame(width: geo.size.width * CGFloat(v ?? 0) / 100)
                }
            }.frame(height: 7)
        }
    }

    var statsRow: some View {
        HStack(spacing: 14) {
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "flame.fill").foregroundStyle(Theme.gold)
                    Text(m.puffCount.map { "\($0)" } ?? "--")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.text)
                    Text("累计根数").font(.footnote).foregroundStyle(Theme.sub)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "bolt.fill").foregroundStyle(Theme.gold)
                    Text(m.chargerVoltage.map { String(format: "%.2f", $0) } ?? "--")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.text)
                    Text("充电盒电压 V").font(.footnote).foregroundStyle(Theme.sub)
                }
            }
        }
    }

    var quickActions: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "快捷操作")
            Card {
                VStack(spacing: 14) {
                    Button {
                        m.vibrating ? m.stopFind() : m.findDevice()
                    } label: {
                        HStack {
                            Image(systemName: m.vibrating ? "stop.circle.fill" : "iphone.radiowaves.left.and.right")
                            Text(m.vibrating ? "停止震动" : "震动寻机")
                                .fontWeight(.semibold)
                            Spacer()
                            Text("10 秒").font(.footnote).foregroundStyle(Theme.sub)
                        }
                        .foregroundStyle(.white)
                        .padding(.vertical, 14).padding(.horizontal, 16)
                        .background(Theme.gold, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
            }
        }
    }

    var deviceInfo: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "设备信息")
            Card {
                VStack(spacing: 0) {
                    InfoRow("型号", m.model.rawValue)
                    Divider().overlay(Theme.cardStroke)
                    InfoRow("Model No.", m.modelNumber)
                    Divider().overlay(Theme.cardStroke)
                    InfoRow("序列号", m.serialNumber)
                    Divider().overlay(Theme.cardStroke)
                    InfoRow("烟杆固件", m.stickFirmware)
                    if m.model.hasHolder {
                        Divider().overlay(Theme.cardStroke)
                        InfoRow("充电盒固件", m.holderFirmware)
                    }
                    Divider().overlay(Theme.cardStroke)
                    InfoRow("软件版本", m.softwareRevision)
                }
            }
            Button("断开连接", role: .destructive) { m.disconnect() }
                .font(.subheadline.weight(.medium))
                .padding(.top, 2)
        }
    }

    var countersCard: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "原始计数器（实验）")
            Card {
                VStack(spacing: 0) {
                    ForEach(Array(m.counters.enumerated()), id: \.offset) { i, c in
                        if i > 0 { Divider().overlay(Theme.cardStroke) }
                        InfoRow(String(format: "计数器 0x%02X", c.tag), "\(c.value)")
                    }
                }
            }
            Text("0x8E = 累计根数（每加热一根 +1，含未抽完的）。其余含义未确认。下拉刷新可重新读取")
                .font(.caption).foregroundStyle(Theme.sub)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 4)
        }
    }

    var connectCard: some View {
        Card {
            VStack(spacing: 16) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 44)).foregroundStyle(Theme.gold)
                    .padding(.top, 8)
                Text("开盖唤醒 IQOS，贴近手机后搜索")
                    .font(.subheadline).foregroundStyle(Theme.sub)
                switch m.state {
                case .scanning:
                    Button("停止搜索") { m.stopScan() }
                        .buttonStyle(.bordered).tint(Theme.gold)
                case .connecting, .discovering:
                    ProgressView().tint(Theme.gold)
                default:
                    Button {
                        m.startScan()
                    } label: {
                        Text("搜索 IQOS").fontWeight(.semibold)
                            .frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent).tint(Theme.gold)
                    .foregroundStyle(.black)
                    .disabled(m.state == .bluetoothOff)
                }
                if m.savedID != nil, m.state != .ready {
                    Button("忘记设备") { m.forget() }.font(.footnote).foregroundStyle(Theme.sub)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    var foundCard: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "附近设备")
            Card {
                if m.found.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView().tint(Theme.gold)
                        Text("搜索中… 请开盖唤醒 IQOS").foregroundStyle(Theme.sub)
                    }
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(m.found.enumerated()), id: \.element.id) { i, d in
                            if i > 0 { Divider().overlay(Theme.cardStroke) }
                            Button { m.connect(d.peripheral) } label: {
                                HStack {
                                    Text(d.name).foregroundStyle(Theme.text)
                                    Spacer()
                                    Text("\(d.rssi) dBm").font(.caption).foregroundStyle(Theme.sub)
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.sub)
                                }
                                .padding(.vertical, 10)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct InfoRow: View {
    let title: String, value: String?
    init(_ t: String, _ v: String?) { title = t; value = v }
    var body: some View {
        HStack {
            Text(title).foregroundStyle(Theme.text)
            Spacer()
            Text(value?.isEmpty == false ? value! : "--")
                .foregroundStyle(Theme.sub).textSelection(.enabled)
                .monospacedDigit()
        }
        .padding(.vertical, 10)
    }
}

// MARK: - Settings tab

struct SettingsView: View {
    @Environment(IQOSManager.self) private var m

    private func binding(_ get: @escaping () -> Bool?, _ set: @escaping (Bool) -> Void) -> Binding<Bool> {
        Binding(get: { get() ?? false }, set: set)
    }

    var body: some View {
        @Bindable var mb = m
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    HStack {
                        Text("控制").font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.text)
                        Spacer()
                    }
                    .padding(.top, 12)

                    if m.state != .ready {
                        Card {
                            Text("请先在「设备」页连接 IQOS").foregroundStyle(Theme.sub)
                        }
                    } else {
                        VStack(spacing: 12) {
                            SectionTitle(text: "LED 亮度")
                            Card {
                                Picker("LED 亮度", selection: binding({ m.brightnessHigh }) { m.setBrightness(high: $0) }) {
                                    Text("高亮").tag(true)
                                    Text("柔光").tag(false)
                                }
                                .pickerStyle(.segmented)
                            }
                        }

                        if m.model.supportsFlex {
                            VStack(spacing: 12) {
                                SectionTitle(text: "FLEXBATTERY / FLEXPUFF")
                                Card {
                                    VStack(spacing: 16) {
                                        Picker("FlexBattery", selection: binding({ m.flexBatteryEco }) { m.setFlexBattery(eco: $0) }) {
                                            Text("性能").tag(false)
                                            Text("ECO").tag(true)
                                        }
                                        .pickerStyle(.segmented)
                                        ToggleRow(title: "Pause Mode 暂停模式",
                                                  isOn: binding({ m.pauseMode }) { m.setPauseMode($0) })
                                        Divider().overlay(Theme.cardStroke)
                                        ToggleRow(title: "FlexPuff 智能延长口数",
                                                  isOn: binding({ m.flexPuff }) { m.setFlexPuff($0) })
                                    }
                                }
                                Text("性能模式可连续使用；ECO 延长电池寿命")
                                    .font(.caption).foregroundStyle(Theme.sub)
                                    .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 4)
                            }
                        }

                        VStack(spacing: 12) {
                            SectionTitle(text: "功能")
                            Card {
                                VStack(spacing: 16) {
                                    if m.model.supportsAutoStart {
                                        ToggleRow(title: "AutoStart 插入自动加热",
                                                  isOn: binding({ m.autoStart }) { m.setAutoStart($0) })
                                    }
                                    if m.model.supportsAutoStart && m.model.supportsSmartGesture {
                                        Divider().overlay(Theme.cardStroke)
                                    }
                                    if m.model.supportsSmartGesture {
                                        ToggleRow(title: "SmartGesture 抬手唤醒",
                                                  isOn: binding({ m.smartGesture }) { m.setSmartGesture($0) })
                                    }
                                }
                            }
                            Text("SmartGesture 无法从设备读回，开关显示的是本 App 上次写入的值")
                                .font(.caption).foregroundStyle(Theme.sub)
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 4)
                        }

                        VibrationSection()
                    }

                    LockCard()
                    VStack(spacing: 12) {
                        SectionTitle(text: "连接")
                        Card {
                            ToggleRow(title: "自动连接 / 断线重连", isOn: $mb.autoReconnect)
                        }
                    }
                    CustomNameRow()
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
            }
            .background(Theme.sky)
            .navigationBarHidden(true)
        }
    }
}

struct ToggleRow: View {
    let title: String
    @Binding var isOn: Bool
    var body: some View {
        Toggle(isOn: $isOn) {
            Text(title).foregroundStyle(Theme.text)
        }
        .tint(Theme.gold)
    }
}

struct VibrationSection: View {
    @Environment(IQOSManager.self) private var m

    private func toggle(_ title: String, _ kp: WritableKeyPath<VibrationSettings, Bool>) -> some View {
        ToggleRow(title: title, isOn: Binding(
            get: { m.vibration?[keyPath: kp] ?? false },
            set: { new in
                var v = m.vibration ?? VibrationSettings()
                v[keyPath: kp] = new
                m.setVibration(v)
            }))
    }

    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "震动提醒")
            Card {
                VStack(spacing: 16) {
                    if m.vibration == nil {
                        Text("未读取到震动设置").foregroundStyle(Theme.sub)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    toggle("加热开始", \.heatingStart)
                    Divider().overlay(Theme.cardStroke)
                    toggle("可以开始使用", \.startingToUse)
                    Divider().overlay(Theme.cardStroke)
                    toggle("即将结束", \.puffEnd)
                    Divider().overlay(Theme.cardStroke)
                    toggle("手动结束", \.manuallyTerminated)
                    if m.model.supportsChargeStartVibration {
                        Divider().overlay(Theme.cardStroke)
                        ToggleRow(title: "开始充电", isOn: Binding(
                            get: { m.vibration?.chargeStart ?? false },
                            set: { new in
                                var v = m.vibration ?? VibrationSettings()
                                v.chargeStart = new
                                m.setVibration(v)
                            }))
                    }
                }
            }
            Text("写入后自动回读确认")
                .font(.caption).foregroundStyle(Theme.sub)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 4)
        }
    }
}

// MARK: - Debug tab

struct DebugView: View {
    @Environment(IQOSManager.self) private var m
    @State private var hex = ""

    var body: some View {
        @Bindable var mb = m
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    List(m.log) { l in
                        Text(l.text)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(color(l.kind))
                            .listRowInsets(EdgeInsets(top: 2, leading: 12, bottom: 2, trailing: 12))
                            .listRowBackground(Color.clear)
                            .id(l.id)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .background(Theme.sky)
                    .onChange(of: m.log.count) {
                        if let last = m.log.last { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
                Divider().overlay(Theme.cardStroke)
                HStack {
                    TextField("十六进制，如 00 C0 02 23 C3", text: $hex)
                        .font(.system(.body, design: .monospaced))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .foregroundStyle(Theme.text)
                    Button("发送") { m.sendRaw(hex) }
                        .buttonStyle(.borderedProminent).tint(Theme.gold)
                        .foregroundStyle(.black)
                        .disabled(m.state != .ready || hex.isEmpty)
                }
                .padding()
                .background(Theme.sky)
            }
            .navigationTitle("调试")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Toggle("全部设备", isOn: $mb.showAllDevices).toggleStyle(.button).font(.footnote)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    ShareLink(item: m.logText) { Image(systemName: "square.and.arrow.up") }
                    Button { m.log.removeAll() } label: { Image(systemName: "trash") }
                }
            }
        }
    }

    func color(_ k: LogLine.Kind) -> Color {
        switch k {
        case .tx: Theme.goldLight
        case .rx: Theme.green
        case .info: Theme.sub
        case .error: .red
        }
    }
}
// ka-build-trigger
// ka-build-trigger-2


// MARK: - History / cleaning / notify / location

struct HistoryCard: View {
    let puffCount: Int?
    @State private var days: [(String, Int)] = []
    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "每日根数")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("近 7 天").font(.footnote).foregroundStyle(Theme.sub)
                        Spacer()
                        Text("本周共 \(days.reduce(0) { $0 + $1.1 }) 根")
                            .font(.footnote).foregroundStyle(Theme.sub)
                    }
                    if days.allSatisfy({ $0.1 == 0 }) {
                        Text("从今天开始记录，明天就能看到趋势")
                            .font(.footnote).foregroundStyle(Theme.sub)
                    }
                    LineChart(days: days).frame(height: 130)
                }
            }
        }
        .onAppear { record() }
        .onChange(of: puffCount) { _, _ in record() }
    }
    func record() {
        guard let total = puffCount else { days = load(); return }
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        let today = df.string(from: Date())
        var base = UserDefaults.standard.dictionary(forKey: "dayBase") as? [String: Int] ?? [:]
        if base[today] == nil { base[today] = total }
        UserDefaults.standard.set(base, forKey: "dayBase")
        var counts = UserDefaults.standard.dictionary(forKey: "dayCount") as? [String: Int] ?? [:]
        counts[today] = max(0, total - (base[today] ?? total))
        UserDefaults.standard.set(counts, forKey: "dayCount")
        days = load()
    }
    func load() -> [(String, Int)] {
        let counts = UserDefaults.standard.dictionary(forKey: "dayCount") as? [String: Int] ?? [:]
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        let label = DateFormatter(); label.dateFormat = "E"
        return (0..<7).reversed().map { i in
            let d = Calendar.current.date(byAdding: .day, value: -i, to: Date())!
            return (i == 0 ? "今天" : label.string(from: d), counts[df.string(from: d)] ?? 0)
        }
    }
}

struct CleaningCard: View {
    let puffCount: Int?
    @State private var lastClean: Int = UserDefaults.standard.integer(forKey: "lastCleanPuff")
    var body: some View {
        let since = max(0, (puffCount ?? lastClean) - lastClean)
        VStack(spacing: 12) {
            SectionTitle(text: "清洁提醒")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(since >= 200 ? "该清洁烟杆了" : "距下次清洁还有 \(200 - since) 根")
                            .foregroundStyle(Theme.text).fontWeight(.semibold)
                        Spacer()
                        Button("已清洁") {
                            lastClean = puffCount ?? lastClean
                            UserDefaults.standard.set(lastClean, forKey: "lastCleanPuff")
                        }.tint(Theme.gold)
                    }
                    ProgressView(value: Double(min(since, 200)), total: 200).tint(Theme.gold)
                    if let loc = UserDefaults.standard.string(forKey: "lastLocation") {
                        Text("上次连接位置：\(loc)").font(.footnote).foregroundStyle(Theme.sub)
                    }
                }
            }
        }
    }
}

enum Notifier {
    static func lowBattery(_ v: Int) {
        let key = "lowBattDay"
        let today = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970
        guard UserDefaults.standard.double(forKey: key) != today else { return }
        UserDefaults.standard.set(today, forKey: key)
        let c = UNUserNotificationCenter.current()
        c.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            guard ok else { return }
            let content = UNMutableNotificationContent()
            content.title = "IQOS 充电盒电量低"
            content.body = "只剩 \(v)%，记得充电"
            c.add(UNNotificationRequest(identifier: "lowbatt", content: content, trigger: nil))
        }
    }
}

final class LocationSaver: NSObject, CLLocationManagerDelegate {
    static let shared = LocationSaver()
    let mgr = CLLocationManager()
    static func save() {
        shared.mgr.delegate = shared
        shared.mgr.requestWhenInUseAuthorization()
        shared.mgr.requestLocation()
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let l = locs.first else { return }
        CLGeocoder().reverseGeocodeLocation(l) { places, _ in
            if let p = places?.first {
                let name = [p.locality, p.subLocality, p.name].compactMap { $0 }.joined(separator: " ")
                UserDefaults.standard.set(name, forKey: "lastLocation")
            }
        }
    }
    func locationManager(_ m: CLLocationManager, didFailWithError e: Error) {}
}


// MARK: - Siri

struct FindIQOSIntent: AppIntent {
    static var title: LocalizedStringResource = "震动寻找 IQOS"
    func perform() async throws -> some IntentResult & ProvidesDialog {
        await MainActor.run { IQOSManager.shared.findDevice() }
        return .result(dialog: "正在震动寻找你的 IQOS")
    }
}

struct BatteryIQOSIntent: AppIntent {
    static var title: LocalizedStringResource = "IQOS 电量"
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let (c, h) = await MainActor.run { (IQOSManager.shared.chargerBattery, IQOSManager.shared.holderBattery) }
        if let c {
            return .result(dialog: "充电盒 \(c)%\(h.map { "，烟杆 \($0)%" } ?? "")")
        }
        return .result(dialog: "IQOS 还没连接，先打开 App 连一下")
    }
}

struct IQOSShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: FindIQOSIntent(),
                    phrases: ["用 \(.applicationName) 找 IQOS", "让 \(.applicationName) 震动寻找"],
                    shortTitle: "找 IQOS", systemImageName: "iphone.radiowaves.left.and.right")
        AppShortcut(intent: BatteryIQOSIntent(),
                    phrases: ["\(.applicationName) 电量", "用 \(.applicationName) 看电量"],
                    shortTitle: "IQOS 电量", systemImageName: "battery.75percent")
    }
}

// MARK: - AppStore (goal/flavor/cost/name/autolock/widget/liveactivity)

@MainActor
@Observable
final class AppStore {
    static let shared = AppStore()
    var deviceName: String { didSet { UserDefaults.standard.set(deviceName, forKey: "customName") } }
    var goal: Int { didSet { UserDefaults.standard.set(goal, forKey: "dailyGoal") } }
    var autoLock: Bool { didSet { UserDefaults.standard.set(autoLock, forKey: "autoLock") } }
    var flavor: String { didSet { UserDefaults.standard.set(flavor, forKey: "flavor") } }
    var flavors: [String] { didSet { UserDefaults.standard.set(flavors, forKey: "flavors") } }
    var pricePerStick: Double { didSet { UserDefaults.standard.set(pricePerStick, forKey: "pricePerStick") } }
    var weeklyReport: Bool { didSet { UserDefaults.standard.set(weeklyReport, forKey: "weeklyReport"); scheduleWeekly() } }

    init() {
        let d = UserDefaults.standard
        deviceName = d.string(forKey: "customName") ?? "IQOS"
        goal = d.object(forKey: "dailyGoal") as? Int ?? 12
        autoLock = d.object(forKey: "autoLock") as? Bool ?? true
        flavor = d.string(forKey: "flavor") ?? "淡薄荷"
        flavors = d.stringArray(forKey: "flavors") ?? ["淡薄荷", "浓原味"]
        pricePerStick = d.object(forKey: "pricePerStick") as? Double ?? 1.7
        weeklyReport = d.object(forKey: "weeklyReport") as? Bool ?? true
    }

    func dayCounts() -> [String: Int] {
        UserDefaults.standard.dictionary(forKey: "dayCount") as? [String: Int] ?? [:]
    }
    func todayCount() -> Int {
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        return dayCounts()[df.string(from: Date())] ?? 0
    }
    func sum(days: Int) -> Int {
        let counts = dayCounts(); let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        return (0..<days).reduce(0) { acc, i in
            let d = Calendar.current.date(byAdding: .day, value: -i, to: Date())!
            return acc + (counts[df.string(from: d)] ?? 0)
        }
    }
    func monthCount() -> Int {
        let df = DateFormatter(); df.dateFormat = "yyyy-MM"
        let prefix = df.string(from: Date())
        return dayCounts().filter { $0.key.hasPrefix(prefix) }.values.reduce(0, +)
    }

    func syncWidget(_ m: IQOSManager) {
        let d = UserDefaults(suiteName: "group.com.example.iqosremote")
        d?.set(m.chargerBattery ?? 0, forKey: "charger")
        d?.set(m.holderBattery ?? 0, forKey: "holder")
        d?.set(todayCount(), forKey: "today")
        d?.set(goal, forKey: "goal")
        d?.set(sum(days: 7), forKey: "week")
        d?.set(deviceName, forKey: "name")
        d?.set(flavor, forKey: "flavor")
        WidgetCenter.shared.reloadAllTimelines()
    }

    func checkGoal(_ m: IQOSManager) {
        guard autoLock, todayCount() >= goal, m.state == .ready else { return }
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        let today = df.string(from: Date())
        guard UserDefaults.standard.string(forKey: "autoLockedDay") != today else { return }
        UserDefaults.standard.set(today, forKey: "autoLockedDay")
        m.setLocked(true)
        notify(title: "已达今日目标", body: "设备已自动锁定，明天0点解锁")
    }

    func onConnected(_ m: IQOSManager) {
        syncWidget(m)
        // 次日0点自动解锁：锁定日期不是今天则解锁
        if let lockedDay = UserDefaults.standard.string(forKey: "autoLockedDay") {
            let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
            if lockedDay != df.string(from: Date()) {
                m.setLocked(false)
                UserDefaults.standard.removeObject(forKey: "autoLockedDay")
            }
        }
        checkGoal(m)
    }

    func notify(title: String, body: String) {
        let c = UNUserNotificationCenter.current()
        c.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            guard ok else { return }
            let content = UNMutableNotificationContent()
            content.title = title; content.body = body
            c.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
        }
    }

    func scheduleWeekly() {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: ["weeklyReport"])
        guard weeklyReport else { return }
        c.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            guard ok else { return }
            let content = UNMutableNotificationContent()
            content.title = "每周报告"
            content.body = "打开 App 看看这周用了多少次"
            var dc = DateComponents(); dc.weekday = 2; dc.hour = 9
            let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
            c.add(UNNotificationRequest(identifier: "weeklyReport", content: content, trigger: trigger))
        }
    }
}

// MARK: - Live Activity

struct IQOSActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endDate: Date
        var holderBattery: Int
        var todayCount: Int
    }
    var deviceName: String
}

final class LiveActivityManager {
    static let shared = LiveActivityManager()
    private var activity: Activity<IQOSActivityAttributes>?
    func startIfNeeded(name: String, holder: Int?, today: Int) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, activity == nil else { return }
        let attrs = IQOSActivityAttributes(deviceName: name)
        let state = IQOSActivityAttributes.ContentState(
            endDate: Date().addingTimeInterval(360), holderBattery: holder ?? 0, todayCount: today)
        activity = try? Activity.request(attributes: attrs, content: .init(state: state, staleDate: nil))
    }
    func end() {
        Task { await activity?.end(nil, dismissalPolicy: .immediate); activity = nil }
    }
}

// MARK: - Line chart with 10 dashed line

struct LineChart: View {
    let days: [(String, Int)]
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height - 22
            let maxV = max(20, days.map(\.1).max() ?? 0)
            let pts: [CGPoint] = days.enumerated().map { i, d in
                CGPoint(x: w * CGFloat(i) / CGFloat(max(days.count - 1, 1)),
                        y: h - h * CGFloat(d.1) / CGFloat(maxV))
            }
            let y10 = h - h * 10 / CGFloat(maxV)
            ZStack(alignment: .topLeading) {
                Path { p in p.move(to: CGPoint(x: 0, y: y10)); p.addLine(to: CGPoint(x: w, y: y10)) }
                    .stroke(Color.red.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                Text("10").font(.caption2).foregroundStyle(Color.red.opacity(0.7))
                    .position(x: w - 12, y: y10 - 10)
                Path { p in
                    guard let f = pts.first else { return }
                    p.move(to: f); pts.dropFirst().forEach { p.addLine(to: $0) }
                }.stroke(Theme.gold, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                    let pt = pts[i]
                    Circle().fill(i == days.count - 1 ? Theme.text : Color.white)
                        .overlay(Circle().stroke(i == days.count - 1 ? Theme.text : Theme.gold, lineWidth: 3))
                        .frame(width: 11, height: 11).position(pt)
                    Text("\(d.1)").font(.caption.weight(.medium)).foregroundStyle(Theme.text)
                        .position(x: pt.x, y: pt.y - 18)
                    Text(d.0).font(.caption2).foregroundStyle(Theme.sub)
                        .position(x: pt.x, y: h + 12)
                }
            }
        }
    }
}

// MARK: - Control extras

struct LockCard: View {
    @Environment(IQOSManager.self) private var m
    @State private var store = AppStore.shared
    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "设备锁")
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    Text(m.locked == true ? "当前已上锁" : "当前已解锁")
                        .font(.footnote).foregroundStyle(Theme.sub)
                    HStack(spacing: 12) {
                        Button("上锁") { m.setLocked(true) }
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Color.black.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(Theme.text)
                        Button("解锁") { m.setLocked(false) }
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Color.black.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(Theme.text)
                    }
                    Divider().overlay(Theme.cardStroke)
                    Toggle(isOn: $store.autoLock) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("达标自动锁定").foregroundStyle(Theme.text)
                            Text("到今日目标自动上锁，次日0点自动解锁")
                                .font(.caption).foregroundStyle(Theme.sub)
                        }
                    }.tint(.green)
                }
            }
        }
    }
}

struct CustomNameRow: View {
    @State private var store = AppStore.shared
    @State private var editing = false
    @State private var draft = ""
    var body: some View {
        Card {
            Button {
                draft = store.deviceName; editing = true
            } label: {
                HStack {
                    Text("自定义设备名称").foregroundStyle(Theme.text)
                    Spacer()
                    Text(store.deviceName).foregroundStyle(Theme.sub)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Theme.sub)
                }
            }
        }
        .alert("自定义设备名称", isPresented: $editing) {
            TextField("名称", text: $draft)
            Button("取消", role: .cancel) {}
            Button("保存") { if !draft.isEmpty { store.deviceName = draft } }
        }
    }
}

// MARK: - Data tab

struct DataView: View {
    @Environment(IQOSManager.self) private var m
    @State private var store = AppStore.shared
    @State private var showGoalMenu = false
    @State private var newFlavor = ""
    @State private var addingFlavor = false

    var body: some View {
        NavigationStack {
            ZStack(alignment: .topTrailing) {
                ScrollView {
                    VStack(spacing: 18) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("数据").font(.system(size: 30, weight: .bold, design: .rounded))
                                    .foregroundStyle(Theme.text)
                                Text("\(store.deviceName) · \(m.state == .ready ? "已连接" : "上次连接")")
                                    .font(.subheadline).foregroundStyle(Theme.sub)
                            }
                            Spacer()
                        }.padding(.top, 12)

                        Card {
                            VStack(spacing: 0) {
                                summaryRow("本周汇总", "\(store.sum(days: 7))根")
                                Divider().overlay(Theme.cardStroke)
                                summaryRow("本月汇总", "\(store.monthCount())根")
                                Divider().overlay(Theme.cardStroke)
                                summaryRow("累计汇总", "\(m.puffCount ?? 0)根")
                                Divider().overlay(Theme.cardStroke)
                                NavigationLink { CostView() } label: {
                                    summaryRow("花费统计", "本月 ¥\(String(format: "%.0f", Double(store.monthCount()) * store.pricePerStick))")
                                }
                            }
                        }

                        goalCard
                        flavorCard

                        Card {
                            VStack(spacing: 0) {
                                summaryRow("我的设备", "1台")
                                Divider().overlay(Theme.cardStroke)
                                Toggle(isOn: $store.weeklyReport) {
                                    Text("每周报告推送").foregroundStyle(Theme.text)
                                }.tint(.green).padding(.vertical, 8)
                            }
                        }
                    }
                    .padding(.horizontal, 18).padding(.bottom, 28)
                }
                .background(Theme.sky)
                .navigationBarHidden(true)

            }
            .onAppear { store.syncWidget(m) }
        }
    }

    func summaryRow(_ t: String, _ v: String) -> some View {
        HStack {
            Text(t).foregroundStyle(Theme.text)
            Spacer()
            Text(v).foregroundStyle(Theme.sub)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Theme.sub)
        }.padding(.vertical, 12)
    }

    var goalCard: some View {
        let today = store.todayCount()
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("今日目标").font(.footnote).foregroundStyle(Theme.sub)
                    Spacer()
                    Menu {
                        ForEach(1...20, id: \.self) { n in
                            Button {
                                store.goal = n
                                store.syncWidget(m)
                            } label: {
                                if n == store.goal {
                                    Label("\(n)根", systemImage: "checkmark")
                                } else {
                                    Text("\(n)根")
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text("\(store.goal)根")
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Color.black.opacity(0.06), in: Capsule())
                        .foregroundStyle(Theme.text)
                    }
                }
                Text("\(today) / \(store.goal)根\(today >= store.goal ? " · 已达目标" : " · 还可抽\(store.goal - today)根")")
                    .font(.system(size: 24, weight: .light))
                    .foregroundStyle(today >= store.goal ? .red : Theme.text)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.08))
                        Capsule().fill(today >= store.goal ? Color.red : Theme.green)
                            .frame(width: geo.size.width * CGFloat(min(today, store.goal)) / CGFloat(max(store.goal, 1)))
                    }
                }.frame(height: 7)
                HStack {
                    Text("达标自动锁定").font(.footnote).foregroundStyle(Theme.sub)
                    Spacer()
                    Text(store.autoLock ? "已开启" : "已关闭")
                        .font(.footnote)
                        .foregroundStyle(store.autoLock ? Color(red: 0.19, green: 0.66, blue: 0.32) : Theme.sub)
                }
            }
        }
    }

    var flavorCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("当前口味").font(.footnote).foregroundStyle(Theme.sub)
                FlowChips(items: store.flavors, selected: store.flavor) { store.flavor = $0 }
                Button("＋ 自定义") { addingFlavor = true }
                    .font(.subheadline).foregroundStyle(Theme.gold)
            }
        }
        .alert("自定义口味", isPresented: $addingFlavor) {
            TextField("口味名称", text: $newFlavor)
            Button("取消", role: .cancel) {}
            Button("添加") {
                if !newFlavor.isEmpty, !store.flavors.contains(newFlavor) {
                    store.flavors.append(newFlavor); store.flavor = newFlavor
                }
                newFlavor = ""
            }
        }
    }
}

struct FlowChips: View {
    let items: [String]; let selected: String; let onTap: (String) -> Void
    var body: some View {
        HStack(spacing: 8) {
            ForEach(items, id: \.self) { f in
                Button(f) { onTap(f) }
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(f == selected ? Theme.gold : Color.black.opacity(0.06), in: Capsule())
                    .foregroundStyle(f == selected ? .white : Theme.text)
            }
        }
    }
}

// MARK: - Cost

struct CostView: View {
    @Environment(IQOSManager.self) private var m
    @State private var store = AppStore.shared
    @State private var showPrice = false
    @State private var amount = ""
    @State private var unitPack = true

    func money(_ sticks: Int) -> String { String(format: "¥%.1f", Double(sticks) * store.pricePerStick) }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Card {
                    VStack(spacing: 0) {
                        row("今日", money(store.todayCount()))
                        Divider().overlay(Theme.cardStroke)
                        row("本周", money(store.sum(days: 7)))
                        Divider().overlay(Theme.cardStroke)
                        row("本月", money(store.monthCount()))
                        Divider().overlay(Theme.cardStroke)
                        HStack {
                            Text("总花费").fontWeight(.semibold).foregroundStyle(Theme.text)
                            Spacer()
                            Text(money(m.puffCount ?? 0)).fontWeight(.semibold).foregroundStyle(Theme.text)
                            Button("设置烟弹价格") {
                                withAnimation(.spring(duration: 0.35)) { showPrice.toggle() }
                            }.font(.subheadline).foregroundStyle(Theme.gold)
                        }.padding(.vertical, 12)
                    }
                }
                if showPrice {
                    Card {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("设置烟弹价格").font(.footnote).foregroundStyle(Theme.sub)
                            HStack(spacing: 12) {
                                HStack {
                                    TextField("金额", text: $amount)
                                        .keyboardType(.decimalPad)
                                        .font(.title3)
                                    Text("元").foregroundStyle(Theme.sub)
                                }
                                .padding(12)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
                                Picker("", selection: $unitPack) {
                                    Text("包").tag(true)
                                    Text("条").tag(false)
                                }.pickerStyle(.segmented).frame(width: 130)
                            }
                            if let v = Double(amount), v > 0 {
                                Text(unitPack ? "一包20根 → ¥\(String(format: "%.2f", v / 20))/根"
                                              : "一条200根 → ¥\(String(format: "%.2f", v / 200))/根")
                                    .font(.caption).foregroundStyle(Theme.sub)
                            }
                            Button("保存") {
                                if let v = Double(amount), v > 0 {
                                    store.pricePerStick = v / (unitPack ? 20 : 200)
                                }
                                withAnimation { showPrice = false }
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 13)
                            .background(Theme.gold, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundStyle(.white).fontWeight(.semibold)
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    VStack(spacing: 14) {
                        ZStack {
                            Circle().stroke(Theme.gold.opacity(0.55), lineWidth: 3).frame(width: 46, height: 46)
                            Circle().fill(Theme.gold).frame(width: 10, height: 10)
                        }
                        Text("少抽一根，多练一组").font(.headline).tracking(2).foregroundStyle(Theme.text)
                        Text("今天也比昨天好一点").font(.caption).foregroundStyle(Theme.sub)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 70)
                }
            }
            .padding(.horizontal, 18).padding(.bottom, 28)
        }
        .background(Theme.sky)
        .navigationTitle("花费统计")
    }

    func row(_ t: String, _ v: String) -> some View {
        HStack {
            Text(t).foregroundStyle(Theme.text)
            Spacer()
            Text(v).foregroundStyle(Theme.sub)
        }.padding(.vertical, 12)
    }
}
