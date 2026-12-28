//  Views.swift — Ka redesign v2: Apple Weather glass

import SwiftUI
import UserNotifications
import CoreLocation
import AppIntents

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
            DebugView().tabItem { Label("调试", systemImage: "terminal") }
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
            }
            .onChange(of: m.state) { _, v in
                if v == .ready { LocationSaver.save() }
            }
        }
    }

    var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("IQOS").font(.system(size: 30, weight: .bold, design: .rounded))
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
        case .idle: m.savedID != nil && m.autoReconnect ? "等待已保存设备…" : "未连接"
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
                    HStack(spacing: 12) {
                        Button { m.setLocked(true) } label: {
                            Label("上锁", systemImage: "lock.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered).tint(Theme.gold)
                        Button { m.setLocked(false) } label: {
                            Label("解锁", systemImage: "lock.open.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered).tint(Theme.gold)
                    }
                    if let locked = m.locked {
                        Text(locked ? "当前已上锁" : "当前已解锁")
                            .font(.footnote).foregroundStyle(Theme.sub)
                            .frame(maxWidth: .infinity, alignment: .leading)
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

                    VStack(spacing: 12) {
                        SectionTitle(text: "连接")
                        Card {
                            ToggleRow(title: "自动连接 / 断线重连", isOn: $mb.autoReconnect)
                        }
                    }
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
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(days, id: \.0) { d in
                            VStack(spacing: 6) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(d.0 == "今天" ? Theme.text : Theme.gold)
                                        .frame(width: 30, height: max(26, CGFloat(d.1) * 3.2))
                                    Text("\(d.1)")
                                        .font(.caption.weight(.bold)).foregroundStyle(.white)
                                }
                                Text(d.0).font(.caption2).foregroundStyle(Theme.sub)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 110, alignment: .bottom)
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
                    phrases: ["用 \(.applicationName) 找 IQOS", "震动寻找 IQOS"],
                    shortTitle: "找 IQOS", systemImageName: "iphone.radiowaves.left.and.right")
        AppShortcut(intent: BatteryIQOSIntent(),
                    phrases: ["\(.applicationName) 电量", "IQOS 还有多少电"],
                    shortTitle: "IQOS 电量", systemImageName: "battery.75percent")
    }
}
