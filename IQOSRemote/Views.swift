//  Views.swift — StickLog: 纯白电光蓝 + 莫兰迪徽章

import SwiftUI
import UserNotifications
import CoreLocation
import HealthKit
import AppIntents
import WidgetKit
import CryptoKit
import UniformTypeIdentifiers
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
    // 纯白 + 电光蓝
    static let bg = Color.white
    static var sky: LinearGradient {
        LinearGradient(colors: [Color.white,
                                Color(red:0.980,green:0.988,blue:1.0),
                                Color(red:0.957,green:0.969,blue:0.980)],
                       startPoint: .top, endPoint: .bottom)
    }
    static let card = Color(red: 0.980, green: 0.984, blue: 0.988).opacity(0.85)
    static let cardStroke = Color(red: 0.902, green: 0.914, blue: 0.929)
    static let gold = Color(red: 0.039, green: 0.424, blue: 1.0)        // 电光蓝（主色）
    static let goldLight = Color(red: 0.302, green: 0.580, blue: 1.0)   // 浅电光蓝
    static let text = Color(red: 0.067, green: 0.078, blue: 0.094)
    static let sub = Color(red: 0.478, green: 0.510, blue: 0.549)
    static let green = Color(red: 0.204, green: 0.780, blue: 0.349)     // 仅开关
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.cardStroke, lineWidth: 1))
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
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("activated") private var activated = false
    var body: some View {
        if activated { mainTabs } else { ActivationView(activated: $activated) }
    }
    var mainTabs: some View {
        TabView {
            DeviceView().tabItem { Label("设备", systemImage: "dot.radiowaves.left.and.right") }
            SettingsView().tabItem { Label("控制", systemImage: "slider.horizontal.3") }
            DataView().tabItem { Label("数据", systemImage: "chart.bar.fill") }
        }
        .tint(Theme.gold)
        .onChange(of: m.puffCount) { old, new in
            m.saveCache(); AppStore.shared.syncWidget(m)
            guard let new else { return }
            let last = UserDefaults.standard.integer(forKey: "lastPuffTotal")
            if last > 0, new > last {
                for _ in 0..<min(new - last, 30) { AppStore.shared.recordStick() }
                if new - last == 1 { AppStore.shared.applyIntervalLock(m) }
            }
            UserDefaults.standard.set(new, forKey: "lastPuffTotal")
            AppStore.shared.syncWidget(m)
            AppStore.shared.checkGoal(m)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active || phase == .background { AppStore.shared.syncWidget(m) }
        }
    }
}


// MARK: - Activation gate

struct ActivationView: View {
    @Binding var activated: Bool
    @State private var input = ""
    @State private var wrong = false
    // SHA-256 of the activation code (salted); the code itself is not in source.
    private let expectedHash = "c82a51cbc7d0f66a4a8facde1db5fc396831501c1264009e53a93f7b51d91c9a"
    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            Text("STICKLOG").font(.caption.weight(.bold)).tracking(3).foregroundStyle(Theme.gold)
            Text("输入激活码").font(.system(size: 30, weight: .bold)).foregroundStyle(Theme.text)
            Text("首次使用需要激活码，向作者获取")
                .font(.subheadline).foregroundStyle(Theme.sub)
            TextField("KAKA-XXXXXX", text: $input)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .multilineTextAlignment(.center)
                .font(.system(size: 20, weight: .semibold, design: .monospaced))
                .padding(.vertical, 16)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(wrong ? Color.red : Theme.cardStroke))
            if wrong {
                Text("激活码不对，再检查一下").font(.caption).foregroundStyle(.red)
            }
            Button {
                let norm = input.uppercased().filter { $0.isLetter || $0.isNumber }
                let digest = SHA256.hash(data: Data("sticklog:\(norm)".utf8))
                    .map { String(format: "%02x", $0) }.joined()
                if digest == expectedHash { activated = true } else { wrong = true }
            } label: {
                Text("激活").font(.headline).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(Theme.gold, in: RoundedRectangle(cornerRadius: 14))
            }
            Spacer()
        }
        .padding(.horizontal, 28)
        .background(Theme.sky)
    }
}


struct StreakRow: View {
    @State private var store = AppStore.shared
    var body: some View {
        Card {
            HStack(spacing: 12) {
                Text("🔥").font(.system(size: 30))
                VStack(alignment: .leading, spacing: 2) {
                    Text("连续达标 \(store.streakDays) 天").font(.headline).foregroundStyle(Theme.text)
                    Text("历史最长 \(store.bestStreak) 天").font(.caption).foregroundStyle(Theme.sub)
                }
                Spacer()
            }
        }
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
                        todayHero
                        StreakRow()
                        batteryCard
                        statsRow
                        HistoryCard(puffCount: m.puffCount)
                        CleaningCard(puffCount: m.puffCount)
                        quickActions
                        deviceInfo
                    } else if m.chargerBattery != nil {
                        todayHero
                        StreakRow()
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
                d?.synchronize()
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
            .onChange(of: m.holderBattery) { _, _ in AppStore.shared.syncWidget(m) }
        }
    }

    var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("STICKLOG").font(.caption2.weight(.semibold)).tracking(2.4)
                    .foregroundStyle(Theme.goldLight)
                Text(AppStore.shared.deviceName).font(.system(size: 30, weight: .bold))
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

    var todayHero: some View {
        let store = AppStore.shared
        let today = store.todayCount()
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("今日 · 限额 \(store.goal) 根").font(.footnote).foregroundStyle(Theme.sub)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(today)").font(.system(size: 72, weight: .bold)).monospacedDigit()
                        .foregroundStyle(today >= store.goal ? Color(red: 0.66, green: 0.44, blue: 0.33) : Theme.text)
                    Text("/ \(store.goal) 根").font(.title3.weight(.medium)).foregroundStyle(Theme.sub)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.cardStroke.opacity(0.55))
                        Capsule().fill(today >= store.goal ? Color(red: 0.66, green: 0.44, blue: 0.33) : Theme.gold)
                            .frame(width: geo.size.width * CGFloat(min(today, store.goal)) / CGFloat(max(store.goal, 1)))
                    }
                }.frame(height: 5)
                Text(today >= store.goal ? "已达限额" : "还可 \(store.goal - today) 根")
                    .font(.footnote).foregroundStyle(Theme.sub)
            }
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
                if m.model.hasHolder { batteryBar("烟杆", m.holderBattery, Theme.goldLight) }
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
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(Theme.text)
                    Text("累计根数").font(.footnote).foregroundStyle(Theme.sub)
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "bolt.fill").foregroundStyle(Theme.gold)
                    Text(m.chargerVoltage.map { String(format: "%.2f", $0) } ?? "--")
                        .font(.system(size: 28, weight: .bold))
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
                    Divider().overlay(Theme.cardStroke)
                    InfoRow("记录天数", AppStore.shared.dayCounts().isEmpty ? nil : "\(AppStore.shared.dayCounts().count) 天")
                }
            }
            Button("断开连接", role: .destructive) { m.disconnect() }
                .font(.subheadline.weight(.medium))
                .padding(.top, 2)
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
                    .foregroundStyle(.white)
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
                        Text("控制").font(.system(size: 30, weight: .bold))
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
                    Card {
                        Toggle(isOn: Binding(get: { AppStore.shared.intervalReminder }, set: { AppStore.shared.intervalReminder = $0 })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("间隔提醒").foregroundStyle(Theme.text)
                                Text("超过2小时鼓励，1小时内连抽提醒").font(.caption).foregroundStyle(Theme.sub)
                            }
                        }.tint(.green)
                    }
                    VStack(spacing: 12) {
                        SectionTitle(text: "连接")
                        Card {
                            VStack(spacing: 16) {
                                ToggleRow(title: "自动连接 / 断线重连", isOn: $mb.autoReconnect)
                                Divider().overlay(Theme.cardStroke)
                                ToggleRow(title: "后台刷新", isOn: $mb.backgroundRefresh)
                            }
                        }
                        Text("后台刷新：切到后台也保持连接记根数，需在 Xcode 开启 Background Modes 的蓝牙选项")
                            .font(.caption).foregroundStyle(Theme.sub)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 4)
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
        .tint(.green)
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
                        .foregroundStyle(.white)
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
        var counts = UserDefaults.standard.dictionary(forKey: "dayCount") as? [String: Int] ?? [:]
        var base = UserDefaults.standard.dictionary(forKey: "dayBase") as? [String: Int] ?? [:]
        if base[today] == nil { base[today] = total - (counts[today] ?? 0) }
        UserDefaults.standard.set(base, forKey: "dayBase")
        counts[today] = max(counts[today] ?? 0, total - (base[today] ?? total))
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
                        Text(since >= 200 ? "该清洁烟杆了" : "距下次清洁还有 \(200 - since) 根 · 已用 \(since)/200")
                            .foregroundStyle(Theme.text).fontWeight(.semibold)
                        Spacer()
                        Button("已清洁") {
                            lastClean = puffCount ?? lastClean
                            UserDefaults.standard.set(lastClean, forKey: "lastCleanPuff")
                        }.tint(Theme.gold)
                    }
                    ProgressView(value: Double(min(since, 200)), total: 200).tint(Theme.gold)
                    if UserDefaults.standard.object(forKey: "lastCleanPuff") == nil, let puffCount {
                        Text("首次记录：从现在起每 200 根提醒清洁").font(.footnote).foregroundStyle(Theme.sub)
                            .onAppear { lastClean = puffCount; UserDefaults.standard.set(lastClean, forKey: "lastCleanPuff") }
                    }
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
    private var pendingStickPlace = false
    static func save() {
        shared.mgr.delegate = shared
        shared.mgr.requestWhenInUseAuthorization()
        shared.mgr.requestLocation()
    }
    /// Record where a stick was smoked, for the frequent-places card.
    /// Only when location permission was already granted; never prompts.
    /// Throttled so catch-up bursts record at most one place per minute.
    static func recordStickPlace() {
        let status = shared.mgr.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else { return }
        let last = UserDefaults.standard.double(forKey: "lastStickPlaceAt")
        guard Date().timeIntervalSince1970 - last > 60 else { return }
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "lastStickPlaceAt")
        shared.mgr.delegate = shared
        shared.pendingStickPlace = true
        shared.mgr.requestLocation()
    }
    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let l = locs.first else { return }
        if pendingStickPlace {
            pendingStickPlace = false
            var places = UserDefaults.standard.array(forKey: "stickPlaces") as? [[Double]] ?? []
            places.append([l.coordinate.latitude, l.coordinate.longitude, Date().timeIntervalSince1970])
            if places.count > 5000 { places.removeFirst(places.count - 5000) }
            UserDefaults.standard.set(places, forKey: "stickPlaces")
        }
        CLGeocoder().reverseGeocodeLocation(l) { places, _ in
            if let p = places?.first {
                let name = [p.locality, p.subLocality, p.name].compactMap { $0 }.joined(separator: " ")
                UserDefaults.standard.set(name, forKey: "lastLocation")
            }
        }
    }
    func locationManager(_ m: CLLocationManager, didFailWithError e: Error) { pendingStickPlace = false }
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

// MARK: - Batch (FIFO) pricing types

/// One inventory batch for a flavour. Smoking consumes oldest batch first;
/// each batch keeps the price/currency it was added at. `cnyPerStick` is
/// locked in at batch creation so later rate/price changes never rewrite it.
struct StockBatch: Codable, Equatable {
    var sticks: Int
    var packPrice: Double      // price per pack of 20, in `currency`
    var currency: String       // CNY / IDR / JPY / KRW / USD
    var cnyPerStick: Double    // converted at creation
}

/// Cost of one smoked stick, recorded at smoke time (CNY).
struct StickCost: Codable, Equatable {
    var t: Double              // timeIntervalSince1970
    var flavor: String
    var cny: Double
}

struct CurrencyOption: Identifiable {
    let code: String
    let symbol: String
    let rateToCNY: Double      // approximate
    var id: String { code }
}

/// Approximate rates to CNY; converted once when a batch is created.
let kCurrencies: [CurrencyOption] = [
    CurrencyOption(code: "CNY", symbol: "¥", rateToCNY: 1),
    CurrencyOption(code: "IDR", symbol: "Rp", rateToCNY: 0.00044),
    CurrencyOption(code: "JPY", symbol: "JP¥", rateToCNY: 0.046),
    CurrencyOption(code: "KRW", symbol: "₩", rateToCNY: 0.005),
    CurrencyOption(code: "USD", symbol: "$", rateToCNY: 7.2),
]
func currencyOption(_ code: String) -> CurrencyOption {
    kCurrencies.first { $0.code == code } ?? kCurrencies[0]
}
/// Default price when none was ever set: ¥25/pack.
let kDefaultPackPriceCNY: Double = 25
let kDefaultPricePerStick: Double = kDefaultPackPriceCNY / 20   // ¥1.25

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
    var intervalReminder: Bool { didSet { UserDefaults.standard.set(intervalReminder, forKey: "intervalReminder") } }
    var intervalLock: Bool { didSet {
        UserDefaults.standard.set(intervalLock, forKey: "intervalLock")
        if intervalLock, UserDefaults.standard.object(forKey: "intervalLockStart") == nil {
            UserDefaults.standard.set(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970, forKey: "intervalLockStart")
        }
    } }
    var intervalLockBase: Int { didSet { UserDefaults.standard.set(intervalLockBase, forKey: "intervalLockBase") } }
    var intervalLockCap: Int { didSet { UserDefaults.standard.set(intervalLockCap, forKey: "intervalLockCap") } }
    var dailyReport: Bool { didSet { UserDefaults.standard.set(dailyReport, forKey: "dailyReport"); scheduleDaily() } }
    var autoGoal: Bool { didSet {
        UserDefaults.standard.set(autoGoal, forKey: "autoGoal")
        if autoGoal {
            UserDefaults.standard.set(Calendar.current.startOfDay(for: Date()).timeIntervalSince1970, forKey: "autoGoalStart")
            UserDefaults.standard.set(goal, forKey: "autoGoalStartGoal")
        }
    } }
    var autoGoalFloor: Int { didSet { UserDefaults.standard.set(autoGoalFloor, forKey: "autoGoalFloor") } }
    var stockSticks: Int { didSet { UserDefaults.standard.set(stockSticks, forKey: "stockSticks") } }
    /// Per-flavour stock; stockSticks is kept as the synced total for compatibility.
    var flavorStock: [String: Int] { didSet { UserDefaults.standard.set(flavorStock, forKey: "flavorStock") } }
    /// Per-flavour FIFO batch queues (oldest first). Source of truth for stock;
    /// flavorStock/stockSticks are derived totals. Stored as JSON string so
    /// backup export (JSONSerialization) stays valid.
    var flavorBatches: [String: [StockBatch]] { didSet { Self.persistJSON(flavorBatches, key: "flavorBatches") } }
    /// Per-stick CNY cost recorded at smoke time; history never reprices.
    var stickCosts: [StickCost] { didSet { Self.persistJSON(stickCosts, key: "stickCostLog") } }
    static func persistJSON<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value),
           let text = String(data: data, encoding: .utf8) {
            UserDefaults.standard.set(text, forKey: key)
        }
    }
    static func loadJSON<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let text = UserDefaults.standard.string(forKey: key),
              let data = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
    /// Per-flavour 1-5 star ratings; absent key = unrated.
    var flavorRatings: [String: Int] { didSet { UserDefaults.standard.set(flavorRatings, forKey: "flavorRatings") } }
    var savingsName: String { didSet { UserDefaults.standard.set(savingsName, forKey: "savingsName") } }
    var savingsAmount: Double { didSet { UserDefaults.standard.set(savingsAmount, forKey: "savingsAmount") } }
    var dataVersion = 0

    init() {
        let d = UserDefaults.standard
        deviceName = d.string(forKey: "customName") ?? "IQOS"
        goal = d.object(forKey: "dailyGoal") as? Int ?? 12
        autoLock = d.object(forKey: "autoLock") as? Bool ?? true
        let localFlavor = d.string(forKey: "flavor") ?? "淡薄荷"
        var localFlavors = d.stringArray(forKey: "flavors") ?? ["淡薄荷", "浓原味"]
        if localFlavors.isEmpty { localFlavors = ["淡薄荷"] }
        if !localFlavors.contains(localFlavor) { localFlavors.append(localFlavor) }
        flavor = localFlavor
        flavors = localFlavors
        pricePerStick = d.object(forKey: "pricePerStick") as? Double ?? kDefaultPricePerStick
        weeklyReport = d.object(forKey: "weeklyReport") as? Bool ?? true
        intervalReminder = d.object(forKey: "intervalReminder") as? Bool ?? true
        savingsName = d.string(forKey: "savingsName") ?? "一双跑鞋"
        savingsAmount = d.object(forKey: "savingsAmount") as? Double ?? 899
        intervalLock = d.object(forKey: "intervalLock") as? Bool ?? false
        intervalLockBase = d.object(forKey: "intervalLockBase") as? Int ?? 30
        intervalLockCap = d.object(forKey: "intervalLockCap") as? Int ?? 60
        dailyReport = d.object(forKey: "dailyReport") as? Bool ?? true
        autoGoal = d.object(forKey: "autoGoal") as? Bool ?? false
        autoGoalFloor = d.object(forKey: "autoGoalFloor") as? Int ?? 8
        // Use locals until every stored property is initialized; reading
        // self.flavor/flavors/stockSticks earlier is a compile error.
        let localStock: [String: Int]
        if let saved = d.dictionary(forKey: "flavorStock") as? [String: Int] {
            localStock = saved
        } else {
            // Migration: assign the existing total to the current flavour.
            let total = d.object(forKey: "stockSticks") as? Int ?? 0
            localStock = total > 0 ? [localFlavor: total] : [:]
        }
        // Batch migration: existing counts become one batch per flavour at
        // the previously set global price, or ¥25/pack if never set.
        let localBatches: [String: [StockBatch]]
        if let saved = Self.loadJSON([String: [StockBatch]].self, key: "flavorBatches") {
            localBatches = saved.mapValues { $0.filter { $0.sticks > 0 } }
        } else {
            let perStick = d.object(forKey: "pricePerStick") as? Double ?? kDefaultPricePerStick
            var migrated: [String: [StockBatch]] = [:]
            for (f, n) in localStock where n > 0 {
                migrated[f] = [StockBatch(sticks: n, packPrice: perStick * 20,
                                          currency: "CNY", cnyPerStick: perStick)]
            }
            localBatches = migrated
        }
        flavorBatches = localBatches
        stickCosts = Self.loadJSON([StickCost].self, key: "stickCostLog") ?? []
        flavorStock = localBatches.mapValues { $0.reduce(0) { $0 + $1.sticks } }
        flavorRatings = (d.dictionary(forKey: "flavorRatings") as? [String: Int] ?? [:])
            .filter { (1...5).contains($0.value) }
        stockSticks = localBatches.values.reduce(0) { $0 + $1.reduce(0) { $0 + $1.sticks } }
        // didSet does not fire in init; persist the migrated state explicitly.
        d.set(flavors, forKey: "flavors")
        d.set(flavorStock, forKey: "flavorStock")
        d.set(stockSticks, forKey: "stockSticks")
        Self.persistJSON(flavorBatches, key: "flavorBatches")
    }
    /// Totals are always derived from batch queues.
    private func syncStockTotal() {
        flavorStock = flavorBatches.mapValues { $0.reduce(0) { $0 + $1.sticks } }
        stockSticks = flavorStock.values.reduce(0, +)
    }
    func stock(of f: String) -> Int { flavorStock[f] ?? 0 }
    func batches(of f: String) -> [StockBatch] { flavorBatches[f] ?? [] }
    /// 设置: flavour's whole stock becomes ONE batch at entered price.
    func setStock(_ value: Int, for f: String, packPrice: Double, currency: String) {
        let target = max(0, value)
        let price = packPrice > 0 ? packPrice : kDefaultPackPriceCNY
        let cur = packPrice > 0 ? currency : "CNY"
        let perStick = price * currencyOption(cur).rateToCNY / 20
        if target == 0 { flavorBatches.removeValue(forKey: f) }
        else { flavorBatches[f] = [StockBatch(sticks: target, packPrice: price,
                                              currency: cur, cnyPerStick: perStick)] }
        syncStockTotal()
        dataVersion += 1
    }
    /// 加库存: append a NEW batch; FIFO means old batches smoked first.
    func addStock(_ value: Int, for f: String, packPrice: Double, currency: String) {
        let added = max(0, value)
        guard added > 0 else { return }
        let price = packPrice > 0 ? packPrice : kDefaultPackPriceCNY
        let cur = packPrice > 0 ? currency : "CNY"
        let perStick = price * currencyOption(cur).rateToCNY / 20
        var queue = batches(of: f)
        queue.append(StockBatch(sticks: added, packPrice: price,
                                currency: cur, cnyPerStick: perStick))
        flavorBatches[f] = queue
        syncStockTotal()
        dataVersion += 1
    }
    /// Consume one stick FIFO from the current flavour and record its cost.
    /// No stock: fall back to the global/default price (¥25/pack if unset).
    /// Returns remaining stock of the flavour, or nil if there was none.
    @discardableResult
    func consumeStickFIFO() -> Int? {
        var queue = batches(of: flavor)
        var cost = pricePerStick
        var remaining: Int? = nil
        if !queue.isEmpty {
            cost = queue[0].cnyPerStick
            queue[0].sticks -= 1
            if queue[0].sticks <= 0 { queue.removeFirst() }
            if queue.isEmpty { flavorBatches.removeValue(forKey: flavor) } else { flavorBatches[flavor] = queue }
            syncStockTotal()
            remaining = stock(of: flavor)
        }
        stickCosts.append(StickCost(t: Date().timeIntervalSince1970, flavor: flavor, cny: cost))
        if stickCosts.count > 10000 { stickCosts.removeFirst(stickCosts.count - 10000) }
        return remaining
    }
    /// Spending for `sticks` sticks since `since` (nil = all time):
    /// recorded per-stick costs where available; the rest (history before
    /// batch pricing) at the global/default price.
    func spending(sticks: Int, since: Date?) -> Double {
        let rec = stickCosts.filter { since == nil || $0.t >= since!.timeIntervalSince1970 }
        let recorded = rec.reduce(0) { $0 + $1.cny }
        let unrecorded = max(0, sticks - rec.count)
        return recorded + Double(unrecorded) * pricePerStick
    }
    var todaySpending: Double { spending(sticks: todayCount(), since: Calendar.current.startOfDay(for: Date())) }
    var weekSpending: Double {
        let start = Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: Date()))!
        return spending(sticks: sum(days: 7), since: start)
    }
    var monthSpending: Double {
        let start = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date()))!
        return spending(sticks: monthCount(), since: start)
    }
    func spending(onDay day: String, sticks: Int) -> Double {
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        guard let date = df.date(from: day) else { return Double(sticks) * pricePerStick }
        let start = Calendar.current.startOfDay(for: date)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        let rec = stickCosts.filter { $0.t >= start.timeIntervalSince1970 && $0.t < end.timeIntervalSince1970 }
        return rec.reduce(0) { $0 + $1.cny } + Double(max(0, sticks - rec.count)) * pricePerStick
    }
    /// e.g. "40支 · Rp32,000/包 ≈ ¥14.1/包 · ¥0.70/支"
    func batchText(_ b: StockBatch) -> String {
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.maximumFractionDigits = (b.currency == "CNY" || b.currency == "USD") ? 2 : 0
        let price = nf.string(from: NSNumber(value: b.packPrice)) ?? "\(Int(b.packPrice))"
        return "\(b.sticks)支 · \(currencyOption(b.currency).symbol)\(price)/包 ≈ ¥\(String(format: "%.1f", b.cnyPerStick * 20))/包 · ¥\(String(format: "%.2f", b.cnyPerStick))/支"
    }
    func addFlavor(_ name: String) {
        guard !name.isEmpty, !flavors.contains(name) else { return }
        flavors.append(name)
        flavor = name
        dataVersion += 1
    }
    /// Sticks smoked in the last 30 days and how many of those days have
    /// records. When fewer than 30 days are recorded, the recorded-day
    /// count is the denominator, so a short history still forecasts.
    var recent30Stats: (total: Int, recordedDays: Int) {
        let counts = dayCounts(); let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        var total = 0, recorded = 0
        for i in 0..<30 {
            let d = Calendar.current.date(byAdding: .day, value: -i, to: Date())!
            if let c = counts[df.string(from: d)], c > 0 { total += c; recorded += 1 }
        }
        return (total, recorded)
    }
    /// Average sticks/day over the last 30 days (per recorded day when
    /// history is shorter); nil only when nothing was recorded at all.
    var dailyAverage30: Double? {
        let s = recent30Stats
        guard s.recordedDays > 0, s.total > 0 else { return nil }
        return Double(s.total) / Double(s.recordedDays)
    }
    /// Forecast days the given stock lasts at the given daily rate.
    func daysLeft(stock: Int, rate: Double?) -> Int? {
        guard let rate, rate > 0 else { return nil }
        return Int((Double(stock) / rate).rounded())
    }
    /// Total forecast days for all stock at the 30-day average.
    var totalDaysLeft: Int? { daysLeft(stock: stockSticks, rate: dailyAverage30) }
    /// Per-flavour days allocated by stock share of total days, so the
    /// flavour days sum exactly to the total (largest-remainder rounding).
    /// 0-stock flavours get 0. Nil when there is no forecast.
    func flavorDaysAllocation() -> [String: Int]? {
        guard let totalDays = totalDaysLeft, stockSticks > 0 else { return nil }
        let names = flavors + flavorBatches.keys.filter { !flavors.contains($0) }.sorted()
        var result: [String: Int] = [:]
        var remainders: [(name: String, frac: Double)] = []
        var assigned = 0
        for f in names {
            let sticks = stock(of: f)
            if sticks <= 0 { result[f] = 0; continue }
            let exact = Double(sticks) / Double(stockSticks) * Double(totalDays)
            let base = Int(exact.rounded(.down))
            result[f] = base
            assigned += base
            remainders.append((f, exact - Double(base)))
        }
        var left = totalDays - assigned
        for r in remainders.sorted(by: { $0.frac > $1.frac }) where left > 0 {
            result[r.name, default: 0] += 1
            left -= 1
        }
        return result
    }
    var stockRunOutDate: Date? {
        guard let days = totalDaysLeft else { return nil }
        return Calendar.current.date(byAdding: .day, value: days, to: Date())
    }
    /// Rename a flavour everywhere: list, current, stock key and history,
    /// so flavour statistics do not split. Returns false if invalid/duplicate.
    @discardableResult
    func renameFlavor(_ old: String, to rawNew: String) -> Bool {
        let new = rawNew.trimmingCharacters(in: .whitespaces)
        guard !new.isEmpty, new != old, !flavors.contains(new),
              let idx = flavors.firstIndex(of: old) else { return false }
        flavors[idx] = new
        if flavor == old { flavor = new }
        if let queue = flavorBatches.removeValue(forKey: old) {
            flavorBatches[new] = batches(of: new) + queue
        }
        stickCosts = stickCosts.map { $0.flavor == old ? StickCost(t: $0.t, flavor: new, cny: $0.cny) : $0 }
        var fl = UserDefaults.standard.dictionary(forKey: "flavorLog") as? [String: [String: Int]] ?? [:]
        for day in fl.keys {
            if let c = fl[day]?.removeValue(forKey: old) {
                fl[day, default: [:]][new, default: 0] += c
            }
        }
        UserDefaults.standard.set(fl, forKey: "flavorLog")
        if let r = flavorRatings.removeValue(forKey: old) { flavorRatings[new] = r }
        syncStockTotal()
        dataVersion += 1
        return true
    }
    /// Delete a flavour from the selectable list and drop its stock row.
    /// Historical flavour statistics are retained. Last flavour is kept.
    @discardableResult
    func deleteFlavor(_ f: String) -> Bool {
        guard flavors.count > 1, flavors.contains(f) else { return false }
        flavors.removeAll { $0 == f }
        flavorBatches.removeValue(forKey: f)
        flavorRatings.removeValue(forKey: f)
        if flavor == f { flavor = flavors.first ?? "淡薄荷" }
        syncStockTotal()
        dataVersion += 1
        return true
    }
    /// Set a 1-5 star rating; tapping the current rating again clears it.
    func rateFlavor(_ f: String, stars: Int) {
        if flavorRatings[f] == stars {
            flavorRatings.removeValue(forKey: f)
        } else {
            flavorRatings[f] = min(max(stars, 1), 5)
        }
        dataVersion += 1
    }
    /// Flavours for the ranking card: rated first (rating desc, then count
    /// desc), unrated last (count desc). Count = all-time sticks smoked.
    var rankedFlavors: [(name: String, count: Int, rating: Int?)] {
        let counts = Dictionary(uniqueKeysWithValues: flavorSummary(days: nil))
        return flavors
            .map { (name: $0, count: counts[$0] ?? 0, rating: flavorRatings[$0]) }
            .sorted {
                switch ($0.rating, $1.rating) {
                case let (a?, b?): return a != b ? a > b : $0.count > $1.count
                case (_?, nil): return true
                case (nil, _?): return false
                case (nil, nil): return $0.count > $1.count
                }
            }
    }
    /// This calendar year's flavour rows for the annual report:
    /// rating desc (unrated last), then year count desc.
    var annualFlavorRows: [(name: String, count: Int, rating: Int?, share: Double)] {
        let year = String(Calendar.current.component(.year, from: Date()))
        let fl = UserDefaults.standard.dictionary(forKey: "flavorLog") as? [String: [String: Int]] ?? [:]
        var counts: [String: Int] = [:]
        for (day, c) in fl where day.hasPrefix(year) {
            for (f, n) in c { counts[f, default: 0] += n }
        }
        let total = max(counts.values.reduce(0, +), 1)
        let names = Array(Set(flavors + Array(counts.keys)))
        return names
            .map { (name: $0, count: counts[$0] ?? 0, rating: flavorRatings[$0],
                    share: Double(counts[$0] ?? 0) / Double(total)) }
            .filter { $0.count > 0 || $0.rating != nil }
            .sorted {
                switch ($0.rating, $1.rating) {
                case let (a?, b?): return a != b ? a > b : $0.count > $1.count
                case (_?, nil): return true
                case (nil, _?): return false
                case (nil, nil): return $0.count > $1.count
                }
            }
    }
    func applyAutoGoal() {
        guard autoGoal else { return }
        let start = UserDefaults.standard.double(forKey: "autoGoalStart")
        let startGoal = UserDefaults.standard.integer(forKey: "autoGoalStartGoal")
        guard start > 0, startGoal > 0 else { return }
        let days = Calendar.current.dateComponents([.day],
            from: Date(timeIntervalSince1970: start),
            to: Calendar.current.startOfDay(for: Date())).day ?? 0
        let target = max(autoGoalFloor, startGoal - max(0, days) / 7)
        if target < goal {
            goal = target
            notify(title: "今日限额已下调", body: "自动降限额：本周限额 \(target) 根")
        }
    }
    var streakDays: Int {
        let counts = dayCounts(); let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        var streak = 0
        for i in 0...365 {
            let day = Calendar.current.date(byAdding: .day, value: -i, to: Date())!
            guard let c = counts[df.string(from: day)] else {
                if i == 0 { continue } else { break }
            }
            if c <= goal { streak += 1 } else { break }
        }
        return streak
    }
    var bestStreak: Int {
        let counts = dayCounts()
        var best = 0, run = 0
        for key in counts.keys.sorted() {
            if let c = counts[key], c <= goal { run += 1; best = max(best, run) } else { run = 0 }
        }
        return max(best, streakDays)
    }
    func exportCSV() -> URL {
        let counts = dayCounts()
        var text = "date,count\n"
        for key in counts.keys.sorted() { text += "\(key),\(counts[key] ?? 0)\n" }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sticklog.csv")
        try? text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
    func exportBackup() -> URL {
        let keys = ["dayCount","stickLog","flavorLog","badgeDates","knownBadges","dailyGoal","flavor","flavors","pricePerStick","customName","autoLock","intervalLock","intervalLockBase","intervalLockCap","savingsAmount","stockSticks","flavorStock","flavorBatches","stickCostLog","flavorRatings","stickPlaces","placeLabels"]
        var dict: [String: Any] = [:]
        for k in keys { if let v = UserDefaults.standard.object(forKey: k) { dict[k] = v } }
        let data = (try? JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted])) ?? Data()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("sticklog-backup.json")
        try? data.write(to: url)
        return url
    }
    func importBackup(_ url: URL) -> Bool {
        guard url.startAccessingSecurityScopedResource() else { return false }
        defer { url.stopAccessingSecurityScopedResource() }
        guard let data = try? Data(contentsOf: url),
              let dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return false }
        for (k, v) in dict { UserDefaults.standard.set(v, forKey: k) }
        goal = UserDefaults.standard.object(forKey: "dailyGoal") as? Int ?? goal
        flavor = UserDefaults.standard.string(forKey: "flavor") ?? flavor
        flavors = UserDefaults.standard.stringArray(forKey: "flavors") ?? flavors
        if flavors.isEmpty { flavors = ["淡薄荷"] }
        if !flavors.contains(flavor) { flavors.append(flavor) }
        pricePerStick = dict["pricePerStick"] as? Double ?? kDefaultPricePerStick
        if dict["flavorBatches"] != nil,
           let saved = Self.loadJSON([String: [StockBatch]].self, key: "flavorBatches") {
            flavorBatches = saved.mapValues { $0.filter { $0.sticks > 0 } }
        } else {
            // Old backup without batches: migrate counts at global/default price.
            var counts: [String: Int] = [:]
            if let saved = dict["flavorStock"] as? [String: Int] {
                counts = saved
            } else {
                let total = dict["stockSticks"] as? Int ?? 0
                counts = total > 0 ? [flavor: total] : [:]
            }
            var migrated: [String: [StockBatch]] = [:]
            for (f, n) in counts where n > 0 {
                migrated[f] = [StockBatch(sticks: n, packPrice: pricePerStick * 20,
                                          currency: "CNY", cnyPerStick: pricePerStick)]
            }
            flavorBatches = migrated
        }
        stickCosts = dict["stickCostLog"] != nil ? (Self.loadJSON([StickCost].self, key: "stickCostLog") ?? []) : []
        flavorRatings = (UserDefaults.standard.dictionary(forKey: "flavorRatings") as? [String: Int] ?? [:])
            .filter { (1...5).contains($0.value) }
        syncStockTotal()
        dataVersion += 1
        return true
    }
    /// Today's interval-lock minutes: base + 1 per day since first enabled, capped.
    var intervalLockMinutes: Int {
        let start = UserDefaults.standard.double(forKey: "intervalLockStart")
        guard start > 0 else { return intervalLockBase }
        let days = Calendar.current.dateComponents([.day],
            from: Date(timeIntervalSince1970: start),
            to: Calendar.current.startOfDay(for: Date())).day ?? 0
        return min(intervalLockCap, intervalLockBase + max(0, days))
    }
    var intervalLockUntil: Date? {
        let t = UserDefaults.standard.double(forKey: "intervalLockUntil")
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }
    func applyIntervalLock(_ m: IQOSManager) {
        guard intervalLock, m.state == .ready else { return }
        let mins = intervalLockMinutes
        let until = Date().addingTimeInterval(Double(mins) * 60)
        UserDefaults.standard.set(until.timeIntervalSince1970, forKey: "intervalLockUntil")
        m.setLocked(true)
        let df = DateFormatter(); df.dateFormat = "HH:mm"
        notify(title: "间隔锁已上锁", body: "锁 \(mins) 分钟，\(df.string(from: until)) 解锁")
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: ["intervalUnlock"])
        let content = UNMutableNotificationContent()
        content.title = "可以解锁了"; content.body = "打开 StickLog 自动解锁"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Double(mins) * 60, repeats: false)
        c.add(UNNotificationRequest(identifier: "intervalUnlock", content: content, trigger: trigger))
    }
    func maybeUnlockInterval(_ m: IQOSManager) {
        guard let until = intervalLockUntil, Date() >= until, m.state == .ready else { return }
        if autoLock, todayCount() >= goal { return }
        UserDefaults.standard.removeObject(forKey: "intervalLockUntil")
        m.setLocked(false)
    }
    func scheduleDaily() {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: ["dailyReport"])
        guard dailyReport else { return }
        let counts = dayCounts(); let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let body = "今日 \(todayCount()) 根 · 昨日 \(counts[df.string(from: yesterday)] ?? 0) 根 · 7日均值 \(String(format: "%.1f", Double(sum(days: 7)) / 7))"
        c.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            guard ok else { return }
            let content = UNMutableNotificationContent()
            content.title = "今日日报"
            content.body = body
            content.sound = .default
            var dc = Calendar.current.dateComponents([.year, .month, .day], from: Date())
            dc.hour = 21; dc.minute = 0
            var fire = Calendar.current.date(from: dc)!
            if fire <= Date() { fire = Calendar.current.date(byAdding: .day, value: 1, to: fire)! }
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            c.add(UNNotificationRequest(identifier: "dailyReport", content: content, trigger: trigger))
        }
    }

    func dayCounts() -> [String: Int] {
        _ = dataVersion
        return UserDefaults.standard.dictionary(forKey: "dayCount") as? [String: Int] ?? [:]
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

    func flavorSummary(days: Int?) -> [(String, Int)] {
        let fl = UserDefaults.standard.dictionary(forKey: "flavorLog") as? [String: [String: Int]] ?? [:]
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        var total: [String: Int] = [:]
        for (day, counts) in fl {
            if let days, let date = df.date(from: day),
               date < Calendar.current.date(byAdding: .day, value: -(days - 1), to: Calendar.current.startOfDay(for: Date()))! { continue }
            for (f, c) in counts { total[f, default: 0] += c }
        }
        return total.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }
    func stickLog() -> [Date] {
        (UserDefaults.standard.array(forKey: "stickLog") as? [Double] ?? []).map { Date(timeIntervalSince1970: $0) }
    }
    func recordStick() {
        var log = stickLog()
        let last = log.last
        log.append(Date())
        if log.count > 5000 { log.removeFirst(log.count - 5000) }
        UserDefaults.standard.set(log.map { $0.timeIntervalSince1970 }, forKey: "stickLog")
        var fl = UserDefaults.standard.dictionary(forKey: "flavorLog") as? [String: [String: Int]] ?? [:]
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        let key = df.string(from: Date())
        fl[key, default: [:]][flavor, default: 0] += 1
        UserDefaults.standard.set(fl, forKey: "flavorLog")
        var counts = UserDefaults.standard.dictionary(forKey: "dayCount") as? [String: Int] ?? [:]
        counts[key, default: 0] += 1
        UserDefaults.standard.set(counts, forKey: "dayCount")
        LocationSaver.recordStickPlace()
        dataVersion += 1
        if let remaining = consumeStickFIFO() {
            if remaining == 29 { notify(title: "库存提醒", body: "\(flavor) 只剩 29 根，记得补货") }
            if stockSticks == 40 { notify(title: "库存提醒", body: "总库存只剩 2 包了，记得补货") }
            if stockSticks == 0 { notify(title: "库存提醒", body: "库存用完了") }
        }
        if intervalReminder, let last {
            let gap = Date().timeIntervalSince(last)
            if gap > 7200 { notify(title: "间隔不错", body: "距上一根超过2小时，保持住") }
            else if gap < 3600 { notify(title: "间隔有点短", body: "距上一根不到1小时，慢一点") }
        }
        checkBadges()
        applyAutoGoal()
        scheduleDaily()
    }
    func savedMoney() -> Double {
        // 少抽 = 限额内省下：按记录天数 * goal - 实际根数
        let counts = dayCounts()
        guard !counts.isEmpty else { return 0 }
        let saved = max(0, counts.count * goal - counts.values.reduce(0, +))
        return Double(saved) * pricePerStick
    }
    func checkBadges() {
        let unlocked = badges().filter { $0.unlocked }.map { $0.id }
        let known = UserDefaults.standard.stringArray(forKey: "knownBadges") ?? []
        var dates = UserDefaults.standard.dictionary(forKey: "badgeDates") as? [String: Double] ?? [:]
        for b in badges() where b.unlocked {
            if dates[b.id] == nil { dates[b.id] = Date().timeIntervalSince1970 }
            if !known.contains(b.id) { notify(title: "徽章解锁", body: b.name) }
        }
        UserDefaults.standard.set(dates, forKey: "badgeDates")
        UserDefaults.standard.set(unlocked, forKey: "knownBadges")
    }
    func badges() -> [Badge] {
        let counts = dayCounts()
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        var streak = 0
        for i in 1...30 {
            let d = Calendar.current.date(byAdding: .day, value: -i, to: Date())!
            if let c = counts[df.string(from: d)], c <= goal { streak += 1 } else { break }
        }
        let best = counts.values.min() ?? 99
        let thisWeek = sum(days: 7), lastWeek = sum(days: 14) - thisWeek
        let log = stickLog()
        var maxGap: Double = 0
        for i in 1..<max(log.count, 1) { maxGap = max(maxGap, log[i].timeIntervalSince(log[i-1])) }
        let lateFree = (1...7).allSatisfy { i in
            let day = Calendar.current.date(byAdding: .day, value: -i, to: Date())!
            return !log.contains { Calendar.current.isDate($0, inSameDayAs: day) && Calendar.current.component(.hour, from: $0) >= 22 }
        } && log.count > 20
        return [
            Badge(id: "streak3", emoji: "🔥", name: "三日克制", desc: "连续3天达标", colors: [Color(red:0.753,green:0.541,blue:0.431), Color(red:0.663,green:0.443,blue:0.333)], unlocked: streak >= 3, progress: "还差\(max(0,3-streak))天", mark: "3", hexagon: true),
            Badge(id: "best", emoji: "🏆", name: "单日最少", desc: "纪录\(best == 99 ? 0 : best)根", colors: [Color(red:0.788,green:0.659,blue:0.416), Color(red:0.690,green:0.553,blue:0.310)], unlocked: best <= goal, progress: "达标一天解锁", mark: "6", hexagon: false),
            Badge(id: "drop", emoji: "🌱", name: "周降20%", desc: "越抽越少", colors: [Color(red:0.561,green:0.663,blue:0.596), Color(red:0.435,green:0.541,blue:0.478)], unlocked: lastWeek > 0 && Double(thisWeek) <= Double(lastWeek) * 0.8, progress: "本周\(thisWeek)/上周\(lastWeek)", mark: "20%", hexagon: true),
            Badge(id: "streak7", emoji: "🌙", name: "七日克制", desc: "连续7天达标", colors: [Color(red:0.494,green:0.576,blue:0.659), Color(red:0.373,green:0.463,blue:0.557)], unlocked: streak >= 7, progress: "还差\(max(0,7-streak))天", mark: "7", hexagon: true),
            Badge(id: "pig", emoji: "¥", name: "花费可控", desc: "本月花费达标", colors: [Color(red:0.761,green:0.604,blue:0.604), Color(red:0.659,green:0.482,blue:0.490)], unlocked: monthSpending <= savingsAmount, progress: "本月¥\(Int(monthSpending))", mark: "¥", hexagon: false),
            Badge(id: "gap", emoji: "⏰", name: "间隔大师", desc: "单次间隔4h", colors: [Color(red:0.498,green:0.639,blue:0.627), Color(red:0.369,green:0.522,blue:0.502)], unlocked: maxGap >= 14400, progress: "最长\(String(format: "%.1f", maxGap/3600))h", mark: "4h", hexagon: true),
            Badge(id: "owl", emoji: "🦉", name: "早睡鸟", desc: "22点后不抽×7", colors: [Color(red:0.608,green:0.557,blue:0.651), Color(red:0.490,green:0.435,blue:0.541)], unlocked: lateFree, progress: "坚持一周", mark: "22", hexagon: false),
            Badge(id: "shoe", emoji: "14", name: "两周克制", desc: "连续14天达标", colors: [Color(red:0.710,green:0.604,blue:0.478), Color(red:0.588,green:0.478,blue:0.361)], unlocked: streak >= 14, progress: "还差\(max(0,14-streak))天", mark: "14", hexagon: true),
        ]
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
        d?.synchronize()
        WidgetCenter.shared.reloadAllTimelines()
    }

    func checkGoal(_ m: IQOSManager) {
        guard autoLock, todayCount() >= goal, m.state == .ready else { return }
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        let today = df.string(from: Date())
        guard UserDefaults.standard.string(forKey: "autoLockedDay") != today else { return }
        UserDefaults.standard.set(today, forKey: "autoLockedDay")
        m.setLocked(true)
        notify(title: "已达今日限额", body: "设备已自动锁定，明天0点解锁")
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
        maybeUnlockInterval(m)
        applyAutoGoal()
        scheduleDaily()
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
                    Toggle(isOn: $store.intervalLock) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("间隔锁").foregroundStyle(Theme.text)
                            Text("每根后锁 \(store.intervalLockMinutes) 分钟，每天+1分钟，上限\(store.intervalLockCap)分钟")
                                .font(.caption).foregroundStyle(Theme.sub)
                        }
                    }.tint(.green)
                    if store.intervalLock {
                        Stepper("起始时长 \(store.intervalLockBase) 分钟", value: $store.intervalLockBase, in: 5...120, step: 5)
                            .foregroundStyle(Theme.text)
                        Stepper("上限 \(store.intervalLockCap) 分钟", value: $store.intervalLockCap, in: 10...240, step: 10)
                            .foregroundStyle(Theme.text)
                        if let until = store.intervalLockUntil, until > Date() {
                            Text("间隔锁解锁时间 \(until.formatted(date: .omitted, time: .shortened))")
                                .font(.caption).foregroundStyle(Theme.sub)
                        }
                    }
                    Divider().overlay(Theme.cardStroke)
                    Toggle(isOn: $store.autoLock) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("达标自动锁定").foregroundStyle(Theme.text)
                            Text("到今日限额自动上锁，次日0点自动解锁")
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


struct TodaySticksCard: View {
    @State private var store = AppStore.shared
    var body: some View {
        let today = store.stickLog().filter { Calendar.current.isDateInToday($0) }
        let gaps: [Double] = zip(today.dropFirst(), today).map { $0.timeIntervalSince($1) }.filter { $0 <= 4 * 3600 }
        let avg = gaps.isEmpty ? nil : gaps.reduce(0, +) / Double(gaps.count) / 60
        VStack(spacing: 12) {
            SectionTitle(text: "今日每根")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text(avg.map { "平均间隔 \(Int($0)) 分钟 · 共 \(max(store.todayCount(), today.count)) 根 · 尼古丁约 \(String(format: "%.1f", Double(max(store.todayCount(), today.count)) * 0.5))mg" } ?? "今天还没有记录")
                        .font(.subheadline).foregroundStyle(Theme.sub)
                    if !today.isEmpty {
                        Text(today.map { $0.formatted(date: .omitted, time: .shortened) }.joined(separator: "  ·  "))
                            .font(.footnote).foregroundStyle(Theme.text)
                            .lineSpacing(6)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}


struct InventoryCard: View {
    @State private var store = AppStore.shared
    @State private var editing: StockEditTarget?
    private let warn = Color(red: 0.96, green: 0.62, blue: 0.04)

    private var rows: [String] {
        store.flavors + store.flavorBatches.keys.filter { !store.flavors.contains($0) }.sorted()
    }

    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "库存")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(store.stockSticks)").font(.system(size: 34, weight: .bold)).monospacedDigit()
                            .foregroundStyle(store.stockSticks <= 40 ? Color(red: 0.66, green: 0.44, blue: 0.33) : Theme.text)
                        Text("根 · 约 \(String(format: "%.1f", Double(store.stockSticks) / 20)) 包")
                            .font(.subheadline).foregroundStyle(Theme.sub)
                        Spacer()
                        if let days = store.totalDaysLeft {
                            Text("还能抽约 \(days) 天")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.gold)
                        }
                    }
                    if let avg = store.dailyAverage30, let out = store.stockRunOutDate {
                        Text("按最近 \(min(store.recent30Stats.recordedDays, 30)) 天平均 \(String(format: "%.1f", avg)) 根/天 · 预计 \(out.formatted(.dateTime.month().day())) 用完")
                            .font(.caption).foregroundStyle(Theme.sub)
                    } else {
                        Text("暂无足够数据预测还能抽几天")
                            .font(.caption).foregroundStyle(Theme.sub)
                    }
                    Divider().overlay(Theme.cardStroke)
                    ForEach(rows, id: \.self) { f in
                        flavorRow(f)
                    }
                    Text("总库存为各口味之和；每抽一根按先进先出扣当前口味最旧批次")
                        .font(.caption).foregroundStyle(Theme.sub)
                }
            }
        }
        .sheet(item: $editing) { target in
            StockEditSheet(flavor: target.flavor,
                           adding: target.adding,
                           sticks: target.adding ? 20 : store.stock(of: target.flavor),
                           packPrice: store.batches(of: target.flavor).last?.packPrice
                               ?? store.pricePerStick * 20,
                           currency: store.batches(of: target.flavor).last?.currency ?? "CNY") { sticks, price, currency in
                if target.adding {
                    store.addStock(sticks, for: target.flavor, packPrice: price, currency: currency)
                } else {
                    store.setStock(sticks, for: target.flavor, packPrice: price, currency: currency)
                }
            }
            .presentationDetents([.medium])
        }
    }

    func flavorRow(_ f: String) -> some View {
        let sticks = store.stock(of: f)
        let low = sticks > 0 && sticks < 30
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(f).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                    .lineLimit(1).minimumScaleFactor(0.8)
                if f == store.flavor {
                    Text("当前").font(.caption2.weight(.semibold)).foregroundStyle(.white)
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Theme.gold, in: Capsule())
                }
                Spacer(minLength: 4)
                Text("\(sticks) 根").font(.subheadline).monospacedDigit().foregroundStyle(Theme.text)
                    .lineLimit(1).minimumScaleFactor(0.8)
                if let days = store.flavorDaysAllocation()?[f] {
                    Text("· 约 \(days) 天").font(.subheadline).foregroundStyle(Theme.sub)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Button("设置") { editing = StockEditTarget(flavor: f, adding: false) }
                .font(.subheadline).foregroundStyle(Theme.gold)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .overlay(RoundedRectangle(cornerRadius: 10)
                    .stroke(Theme.gold.opacity(0.45), lineWidth: 1))
                .buttonStyle(.plain)
                Button("加库存") { editing = StockEditTarget(flavor: f, adding: true) }
                .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Theme.gold, in: RoundedRectangle(cornerRadius: 10))
                .buttonStyle(.plain)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.08))
                    Capsule().fill(low ? warn : Theme.gold)
                        .frame(width: geo.size.width * CGFloat(sticks) / CGFloat(max(store.stockSticks, 1)))
                }
            }.frame(height: 6)
            if !store.batches(of: f).isEmpty {
                Text(store.batches(of: f).map { store.batchText($0) }.joined(separator: " → "))
                    .font(.caption).foregroundStyle(Theme.sub)
            }
            if low {
                Text("低于 30 根，记得补货").font(.caption).foregroundStyle(warn)
            }
        }
        .padding(.vertical, 4)
    }
}


struct StockEditTarget: Identifiable {
    let flavor: String
    let adding: Bool
    var id: String { flavor + (adding ? "#add" : "#set") }
}

/// 库存 sheet: 设置 = total sticks, whole stock one batch at this price.
/// 加库存 = added sticks appended as a new FIFO batch at this price.
struct StockEditSheet: View {
    let flavor: String
    let adding: Bool
    let onSave: (Int, Double, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var sticksText: String
    @State private var priceText: String
    @State private var currency: String

    init(flavor: String, adding: Bool, sticks: Int, packPrice: Double, currency: String,
         onSave: @escaping (Int, Double, String) -> Void) {
        self.flavor = flavor
        self.adding = adding
        self.onSave = onSave
        _sticksText = State(initialValue: "\(sticks)")
        _priceText = State(initialValue: packPrice == packPrice.rounded()
            ? "\(Int(packPrice))" : String(format: "%.2f", packPrice))
        _currency = State(initialValue: currency)
    }
    private var price: Double { Double(priceText.replacingOccurrences(of: ",", with: "")) ?? 0 }
    private var cnyPack: Double { price * currencyOption(currency).rateToCNY }

    var body: some View {
        NavigationStack {
            Form {
                Section(adding ? "增加根数" : "库存根数（总根数）") {
                    TextField("根数", text: $sticksText).keyboardType(.numberPad)
                }
                Section("价格（每包 20 支）") {
                    HStack(spacing: 12) {
                        TextField("金额", text: $priceText).keyboardType(.decimalPad)
                        Picker("货币", selection: $currency) {
                            ForEach(kCurrencies) { c in Text(c.code).tag(c.code) }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                    }
                    if price > 0 {
                        Text("≈ ¥\(String(format: "%.1f", cnyPack))/包 · ¥\(String(format: "%.2f", cnyPack / 20))/支（汇率近似，保存时锁定）")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section {
                    Text(adding
                         ? "新加的根数按这个价格单独记一批，加到现有库存后面；抽的时候先抽旧库存、按旧价格算，旧的抽完再抽这批。"
                         : "填的是这个口味的总根数，保存后全部库存合并成一批，都按这个价格算。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(adding ? "\(flavor)加库存" : "设置\(flavor)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let v = Int(sticksText), v >= 0 {
                            onSave(v, price, currency)
                        }
                        dismiss()
                    }
                    .disabled((Int(sticksText) ?? -1) < (adding ? 1 : 0))
                }
            }
        }
    }
}

struct FlavorRankingCard: View {
    @State private var store = AppStore.shared
    private let amber = Color(red: 0.96, green: 0.62, blue: 0.04)

    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "口味排行")
            Card {
                VStack(alignment: .leading, spacing: 0) {
                    let rows = store.rankedFlavors
                    ForEach(Array(rows.enumerated()), id: \.element.name) { idx, row in
                        if idx > 0 { Divider().overlay(Theme.cardStroke) }
                        HStack(spacing: 10) {
                            Text(row.rating == nil ? "—" : "\(idx + 1)")
                                .font(.headline).monospacedDigit()
                                .foregroundStyle(row.rating == nil ? Theme.sub : Theme.gold)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.name).font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.text)
                                Text(row.rating == nil ? "未评分 · 抽了 \(row.count) 根" : "抽了 \(row.count) 根")
                                    .font(.caption).foregroundStyle(Theme.sub)
                            }
                            Spacer()
                            HStack(spacing: 2) {
                                ForEach(1...5, id: \.self) { star in
                                    Button { store.rateFlavor(row.name, stars: star) } label: {
                                        Image(systemName: star <= (row.rating ?? 0) ? "star.fill" : "star")
                                            .font(.body)
                                            .foregroundStyle(star <= (row.rating ?? 0) ? amber : Color.black.opacity(0.18))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.vertical, 10)
                    }
                    Text("点星星打分，再点一次取消 · 长按口味可改名/删除")
                        .font(.caption).foregroundStyle(Theme.sub)
                        .padding(.top, 4)
                }
            }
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
    @State private var renamingFlavor: String?
    @State private var renameText = ""
    @State private var deletingFlavor: String?
    @State private var flavorMsg: String?
    @State private var showImporter = false
    @State private var importMsg: String?

    var body: some View {
        NavigationStack {
            ZStack(alignment: .topTrailing) {
                ScrollView {
                    VStack(spacing: 18) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("数据").font(.system(size: 30, weight: .bold))
                                    .foregroundStyle(Theme.text)
                                Text("\(store.deviceName) · \(m.state == .ready ? "已连接" : "上次连接")")
                                    .font(.subheadline).foregroundStyle(Theme.sub)
                            }
                            Spacer()
                        }.padding(.top, 12)

                        Card {
                            VStack(spacing: 0) {
                                NavigationLink { SummaryDetailView(kind: .week) } label: { summaryRow("本周汇总", "\(store.sum(days: 7))根") }
                                Divider().overlay(Theme.cardStroke)
                                NavigationLink { SummaryDetailView(kind: .month) } label: { summaryRow("本月汇总", "\(store.monthCount())根") }
                                Divider().overlay(Theme.cardStroke)
                                NavigationLink { SummaryDetailView(kind: .total) } label: { summaryRow("累计汇总", "\(m.puffCount ?? 0)根") }
                                Divider().overlay(Theme.cardStroke)
                                NavigationLink { CostView() } label: {
                                    summaryRow("花费统计", "本月 ¥\(String(format: "%.0f", store.monthSpending))")
                                }
                            }
                        }

                        goalCard
                        BadgeWallCard()
                        SpendingCard()
                        InventoryCard()
                        HeatmapCard()
                        TodaySticksCard()
                        flavorCard
                        FlavorRankingCard()
                        HeartRateCard()
                        SleepLinkCard()
                        PlacesCard()

                        Card {
                            VStack(spacing: 0) {
                                summaryRow("我的设备", "1台")
                                Divider().overlay(Theme.cardStroke)
                                NavigationLink { ShareCardView(annual: false) } label: { summaryRow("战绩卡分享", "生成图片") }
                                Divider().overlay(Theme.cardStroke)
                                NavigationLink { ShareCardView(annual: true) } label: { summaryRow("年度报告", "生成长图") }
                                Divider().overlay(Theme.cardStroke)
                                ShareLink(item: store.exportCSV()) {
                                    summaryRow("导出 CSV", "每日根数")
                                }
                                Divider().overlay(Theme.cardStroke)
                                ShareLink(item: store.exportBackup()) {
                                    summaryRow("导出备份", "JSON")
                                }
                                Divider().overlay(Theme.cardStroke)
                                Button { showImporter = true } label: {
                                    summaryRow("导入备份", "恢复数据")
                                }
                                Divider().overlay(Theme.cardStroke)
                                Toggle(isOn: $store.dailyReport) {
                                    Text("每晚21点日报推送").foregroundStyle(Theme.text)
                                }.tint(.green).padding(.vertical, 8)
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
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
                if case .success(let url) = result {
                    importMsg = store.importBackup(url) ? "备份已恢复" : "导入失败，文件不对"
                }
            }
            .alert(importMsg ?? "", isPresented: Binding(get: { importMsg != nil }, set: { if !$0 { importMsg = nil } })) {
                Button("好") { importMsg = nil }
            }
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
                    Text("今日限额").font(.footnote).foregroundStyle(Theme.sub)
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
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(today)").font(.system(size: 56, weight: .bold)).monospacedDigit()
                        .foregroundStyle(today >= store.goal ? Color(red: 0.66, green: 0.44, blue: 0.33) : Theme.text)
                    Text("/ \(store.goal) 根\(today >= store.goal ? " · 已达限额" : " · 还可抽\(store.goal - today)根")")
                        .font(.subheadline).foregroundStyle(Theme.sub)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.08))
                        Capsule().fill(today >= store.goal ? Color(red: 0.66, green: 0.44, blue: 0.33) : Theme.gold)
                            .frame(width: geo.size.width * CGFloat(min(today, store.goal)) / CGFloat(max(store.goal, 1)))
                    }
                }.frame(height: 7)
                Divider().overlay(Theme.cardStroke)
                Toggle(isOn: $store.autoGoal) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("自动降限额").foregroundStyle(Theme.text)
                        Text("每周限额减1根，降到\(store.autoGoalFloor)根为止")
                            .font(.caption).foregroundStyle(Theme.sub)
                    }
                }.tint(.green)
                if store.autoGoal {
                    Stepper("限额底线 \(store.autoGoalFloor) 根", value: $store.autoGoalFloor, in: 1...20)
                        .foregroundStyle(Theme.text)
                }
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
                Text("当前口味（长按可改名/删除）").font(.footnote).foregroundStyle(Theme.sub)
                FlowChips(items: store.flavors, selected: store.flavor,
                          onTap: { store.flavor = $0 },
                          onRename: { renamingFlavor = $0; renameText = $0 },
                          onDelete: { deletingFlavor = $0 })
                Button("＋ 自定义") { addingFlavor = true }
                    .font(.subheadline).foregroundStyle(Theme.gold)
            }
        }
        .alert("自定义口味", isPresented: $addingFlavor) {
            TextField("口味名称", text: $newFlavor)
            Button("取消", role: .cancel) {}
            Button("添加") {
                let name = newFlavor.trimmingCharacters(in: .whitespaces)
                store.addFlavor(name)
                newFlavor = ""
            }
        }
        .alert("重命名口味", isPresented: Binding(get: { renamingFlavor != nil },
                                                  set: { if !$0 { renamingFlavor = nil } })) {
            TextField("口味名称", text: $renameText)
            Button("取消", role: .cancel) { renamingFlavor = nil }
            Button("保存") {
                if let old = renamingFlavor, !store.renameFlavor(old, to: renameText) {
                    flavorMsg = "改名失败：名称为空或与已有口味重名"
                }
                renamingFlavor = nil
            }
        }
        .alert("删除口味", isPresented: Binding(get: { deletingFlavor != nil },
                                                set: { if !$0 { deletingFlavor = nil } })) {
            Button("取消", role: .cancel) { deletingFlavor = nil }
            Button("删除", role: .destructive) {
                if let f = deletingFlavor, !store.deleteFlavor(f) {
                    flavorMsg = "至少保留一个口味"
                }
                deletingFlavor = nil
            }
        } message: {
            Text("删除「\(deletingFlavor ?? "")」后，该口味库存一并移除；历史口味统计保留。")
        }
        .alert(flavorMsg ?? "", isPresented: Binding(get: { flavorMsg != nil },
                                                     set: { if !$0 { flavorMsg = nil } })) {
            Button("好") { flavorMsg = nil }
        }
    }
}

struct FlowChips: View {
    let items: [String]; let selected: String; let onTap: (String) -> Void
    var onRename: ((String) -> Void)? = nil
    var onDelete: ((String) -> Void)? = nil
    var body: some View {
        HStack(spacing: 8) {
            ForEach(items, id: \.self) { f in
                Button(f) { onTap(f) }
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(f == selected ? Theme.gold : Color.black.opacity(0.06), in: Capsule())
                    .foregroundStyle(f == selected ? .white : Theme.text)
                    .contextMenu {
                        if let onRename {
                            Button { onRename(f) } label: { Label("重命名", systemImage: "pencil") }
                        }
                        if let onDelete, items.count > 1 {
                            Button(role: .destructive) { onDelete(f) } label: { Label("删除口味", systemImage: "trash") }
                        }
                    }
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

    func money(_ amount: Double) -> String { String(format: "¥%.1f", amount) }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Card {
                    VStack(spacing: 0) {
                        row("今日", money(store.todaySpending))
                        Divider().overlay(Theme.cardStroke)
                        row("本周", money(store.weekSpending))
                        Divider().overlay(Theme.cardStroke)
                        row("本月", money(store.monthSpending))
                        Divider().overlay(Theme.cardStroke)
                        HStack {
                            Text("总花费").fontWeight(.semibold).foregroundStyle(Theme.text)
                            Spacer()
                            Text(money(store.spending(sticks: m.puffCount ?? 0, since: nil))).fontWeight(.semibold).foregroundStyle(Theme.text)
                            Button("设置默认价格") {
                                withAnimation(.spring(duration: 0.35)) { showPrice.toggle() }
                            }.font(.subheadline).foregroundStyle(Theme.gold)
                        }.padding(.vertical, 12)
                    }
                }
                flavorPriceCard
                if showPrice {
                    Card {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("设置默认价格（无批次/历史记录时用，默认 ¥25/包）").font(.footnote).foregroundStyle(Theme.sub)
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

    /// Per-flavour FIFO batches with their locked-in prices.
    var flavorPriceCard: some View {
        let names = store.flavors + store.flavorBatches.keys.filter { !store.flavors.contains($0) }.sorted()
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("按口味价格").font(.headline).foregroundStyle(Theme.text)
                ForEach(names, id: \.self) { f in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(f).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                        if store.batches(of: f).isEmpty {
                            Text("无库存批次 · 按默认 ¥25/包").font(.caption).foregroundStyle(Theme.sub)
                        } else {
                            ForEach(Array(store.batches(of: f).enumerated()), id: \.offset) { idx, b in
                                Text("第\(idx + 1)批 \(store.batchText(b))")
                                    .font(.caption).foregroundStyle(Theme.sub)
                            }
                        }
                    }
                }
                Text("抽的时候先扣第 1 批，花费按该批价格记；汇率近似，建批时换算锁定")
                    .font(.caption).foregroundStyle(Theme.sub)
            }
        }
    }
    func flavorCard(days: Int?) -> some View {
        let items = store.flavorSummary(days: days)
        let total = max(items.reduce(0) { $0 + $1.1 }, 1)
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("口味汇总").font(.headline).foregroundStyle(Theme.text)
                if items.isEmpty {
                    Text("暂无记录，之后抽的会按当前口味统计").font(.subheadline).foregroundStyle(Theme.sub)
                } else {
                    ForEach(items, id: \.0) { f, c in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(f).foregroundStyle(Theme.text)
                                Spacer()
                                Text("\(c)根 · \(c * 100 / total)%").foregroundStyle(Theme.sub)
                            }.font(.subheadline)
                            ProgressView(value: Double(c) / Double(total)).tint(Theme.gold)
                        }
                    }
                }
            }
        }
    }
    func row(_ t: String, _ v: String) -> some View {
        HStack {
            Text(t).foregroundStyle(Theme.text)
            Spacer()
            Text(v).foregroundStyle(Theme.sub)
        }.padding(.vertical, 12)
    }
}

// MARK: - Badges / Savings / Heatmap / Share

struct Badge: Identifiable {
    let id: String; let emoji: String; let name: String; let desc: String
    let colors: [Color]; let unlocked: Bool; let progress: String; var mark: String = ""; var hexagon: Bool = true
}

struct BadgeWallCard: View {
    @State private var store = AppStore.shared
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("成就徽章").font(.headline).foregroundStyle(Theme.text)
                    Spacer()
                    Text("已解锁 \(store.badges().filter { $0.unlocked }.count) / \(store.badges().count)")
                        .font(.caption).foregroundStyle(Theme.sub)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                    ForEach(store.badges()) { b in
                      NavigationLink { BadgeDetailView(badge: b) } label: {
                        VStack(spacing: 5) {
                            BadgeArt(badge: b).frame(width: 64, height: 64)
                            .saturation(b.unlocked ? 1 : 0.45).opacity(b.unlocked ? 1 : 0.75)
                            Text(b.name).font(.caption2).fontWeight(.bold).foregroundStyle(Theme.text)
                            Text(b.unlocked ? b.desc : b.progress).font(.system(size: 9)).foregroundStyle(Theme.sub)
                        }
                      }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct SpendingCard: View {
    @State private var store = AppStore.shared
    @State private var editing = false
    @State private var amount = ""
    var monthSpend: Double { store.monthSpending }
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("花费进度").font(.headline).foregroundStyle(Theme.text)
                    Spacer()
                    Button(editing ? "完成" : "设置月预算") {
                        if editing, let a = Double(amount), a > 0 { store.savingsAmount = a }
                        editing.toggle()
                    }.font(.caption)
                }
                HStack {
                    Text("本月已花 ¥\(String(format: "%.1f", monthSpend))").foregroundStyle(Theme.text)
                    Spacer()
                    Text("预算 ¥\(Int(store.savingsAmount))").foregroundStyle(Theme.sub)
                }.font(.subheadline)
                ProgressView(value: min(1, monthSpend / max(1, store.savingsAmount)))
                    .tint(monthSpend > store.savingsAmount ? Color(red: 0.66, green: 0.44, blue: 0.33) : Theme.gold)
                HStack {
                    Text("今日 ¥\(String(format: "%.1f", store.todaySpending))")
                    Spacer()
                    Text("本周 ¥\(String(format: "%.1f", store.weekSpending))")
                    Spacer()
                    Text("剩余 ¥\(Int(max(0, store.savingsAmount - monthSpend)))")
                }.font(.caption).foregroundStyle(Theme.sub)
                if editing {
                    TextField("月预算金额¥", text: $amount).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                }
            }
        }
    }
}

struct HeatmapCard: View {
    @State private var store = AppStore.shared
    var body: some View {
        let log = store.stickLog()
        let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
        let recent = log.filter { $0 > weekAgo }
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("时段热力图 · 本周").font(.headline).foregroundStyle(Theme.text)
                if recent.isEmpty {
                    Text("连接使用后开始记录时段").font(.caption).foregroundStyle(Theme.sub)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 12), spacing: 3) {
                        ForEach(0..<84, id: \.self) { i in
                            let day = i / 12, slot = i % 12
                            let n = recent.filter {
                                Calendar.current.component(.weekday, from: $0) == day + 1 &&
                                Calendar.current.component(.hour, from: $0) / 2 == slot
                            }.count
                            RoundedRectangle(cornerRadius: 3)
                                .fill(n == 0 ? Theme.gold.opacity(0.08) : Theme.gold.opacity(min(1, 0.25 + Double(n) * 0.25)))
                                .frame(height: 14)
                        }
                    }
                    let peak = Dictionary(grouping: recent) { Calendar.current.component(.hour, from: $0) }
                        .max { $0.value.count < $1.value.count }
                    if let peak { Text("已记录 \(recent.count) 根 · 高峰时段 \(peak.key)点 · \(peak.value.count)根").font(.caption).foregroundStyle(Theme.sub) }
                }
            }
        }
    }
}

struct ShareCardView: View {
    let annual: Bool
    @State private var store = AppStore.shared
    @State private var image: Image?
    var card: some View {
        VStack(spacing: 16) {
            Text(store.deviceName).font(.system(size: 28, weight: .bold))
            Text(annual ? "年度报告" : "今日战绩").foregroundStyle(.secondary)
            if annual {
                Text("\(store.dayCounts().values.reduce(0, +))").font(.system(size: 56, weight: .bold))
                Text("全年总根数 · 总花费 ¥\(Int(store.spending(sticks: store.dayCounts().values.reduce(0, +), since: nil)))")
                Text("本月花费 ¥\(Int(store.monthSpending))")
                let rows = store.annualFlavorRows
                if !rows.isEmpty {
                    VStack(spacing: 8) {
                        Text("年度口味排行").font(.headline)
                        ForEach(Array(rows.enumerated()), id: \.element.name) { idx, row in
                            HStack(spacing: 8) {
                                Text(row.rating == nil ? "—" : "\(idx + 1)")
                                    .fontWeight(.bold).foregroundStyle(Theme.gold).frame(width: 22)
                                Text(row.name).fontWeight(.semibold)
                                Spacer()
                                Text(row.rating.map { String(repeating: "★", count: $0) + String(repeating: "☆", count: 5 - $0) } ?? "未评分")
                                    .foregroundStyle(Color(red: 0.96, green: 0.62, blue: 0.04)).font(.caption)
                                Text("\(row.count)根 · \(Int((row.share * 100).rounded()))%")
                                    .foregroundStyle(.secondary).font(.caption)
                            }
                        }
                    }
                    .padding(.top, 6)
                }
            } else {
                Text("\(store.todayCount()) / \(store.goal)根").font(.system(size: 44, weight: .bold))
                Text("本周 \(store.sum(days: 7))根 · 本周花费 ¥\(Int(store.weekSpending))")
            }
            HStack(spacing: 8) {
                ForEach(store.badges().filter { $0.unlocked }) { b in
                    BadgeArt(badge: b).frame(width: 48, height: 48)
                }
            }
            Text("少抽一根，多练一组").font(.caption).foregroundStyle(.secondary)
        }
        .padding(28).frame(width: 340)
        .background(RoundedRectangle(cornerRadius: 24).fill(Theme.bg))
    }
    var body: some View {
        VStack(spacing: 20) {
            card.shadow(radius: 8)
            if let image {
                ShareLink(item: image, preview: SharePreview(annual ? "年度报告" : "战绩卡", image: image)) {
                    Text("分享图片").fontWeight(.bold)
                }
            }
        }
        .padding().background(Theme.sky)
        .onAppear {
            let renderer = ImageRenderer(content: card)
            renderer.scale = 3
            if let ui = renderer.uiImage { image = Image(uiImage: ui) }
        }
    }
}

struct Hexagon: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let pts = [(0.5,0.02),(0.92,0.26),(0.92,0.74),(0.5,0.98),(0.08,0.74),(0.08,0.26)]
        for (i,pt) in pts.enumerated() {
            let point = CGPoint(x: r.minX + pt.0 * r.width, y: r.minY + pt.1 * r.height)
            if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        p.closeSubpath(); return p
    }
}

struct BadgeArt: View {
    let badge: Badge
    var gold: LinearGradient {
        LinearGradient(colors: [Color(red:0.910,green:0.851,blue:0.722), Color(red:0.725,green:0.592,blue:0.357), Color(red:0.937,green:0.882,blue:0.761)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    var body: some View {
        ZStack {
            if badge.hexagon {
                Hexagon().fill(gold)
                Hexagon().fill(LinearGradient(colors: badge.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .padding(3.5)
                Hexagon().fill(Color.white.opacity(0.22))
                    .padding(3.5).mask(Rectangle().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).offset(x: -18))
            } else {
                Circle().fill(gold)
                Circle().fill(Color(red:1,green:0.97,blue:0.93)).padding(3.5)
                Circle().fill(LinearGradient(colors: badge.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .padding(3.5).offset(x: -7, y: 6).mask(Circle().padding(3.5))
                Circle().stroke(gold, lineWidth: 2.5).padding(14).offset(x: 8, y: 2)
            }
            Text(badge.mark)
                .font(.system(size: badge.mark.count > 2 ? 17 : 26, weight: .heavy))
                .foregroundStyle(Color(red:1,green:0.973,blue:0.918))
                .shadow(color: .black.opacity(0.18), radius: 1, y: 1)
        }
        .shadow(color: .black.opacity(0.18), radius: 4, y: 3)
    }
}

struct BadgeDetailView: View {
    let badge: Badge
    @State private var angle: Double = 0
    @State private var dragStart: Double = 0
    var detail: String {
        switch badge.id {
        case "streak3": return "连续3天每日根数不超过今日限额即可解锁。克制不是戒掉，是自己说了算。"
        case "best": return "单日根数创下新低并达标。纪录会一直刷新，看看你能压到几根。"
        case "drop": return "本周总根数比上周减少20%以上。趋势比单日更重要。"
        case "streak7": return "连续7天达标。一整周都守住限额，习惯开始成型。"
        case "pig": return "本月花费不超过月预算。钱花在哪，心里有数。"
        case "gap": return "两根之间间隔超过4小时。间隔拉长，依赖就变轻。"
        case "owl": return "连续7天22点后不使用。睡前那根最难放下，放下就是赢。"
        case "shoe": return "连续14天达标。两周克制，离一个月不远了。"
        default: return badge.desc
        }
    }
    var unlockDate: String {
        let dates = UserDefaults.standard.dictionary(forKey: "badgeDates") as? [String: Double] ?? [:]
        guard badge.unlocked, let t = dates[badge.id] else { return "尚未获得" }
        let df = DateFormatter(); df.dateFormat = "yyyy/MM/dd"
        return df.string(from: Date(timeIntervalSince1970: t))
    }
    var flipped: Bool { cos(angle * .pi / 180) < 0 }
    var body: some View {
        VStack(spacing: 24) {
            Text(badge.name).font(.system(size: 26, weight: .bold)).foregroundStyle(Theme.text)
            ZStack {
                BadgeArt(badge: badge).frame(width: 190, height: 190)
                    .opacity(flipped ? 0 : 1)
                ZStack {
                    if badge.hexagon { Hexagon().fill(Theme.gold) }
                    else { Circle().fill(Theme.gold) }
                    VStack(spacing: 6) {
                        Text("获得日期").font(.caption).foregroundStyle(Color(red:0.910,green:0.851,blue:0.722))
                        Text(unlockDate).font(.headline).foregroundStyle(.white)
                    }
                }
                .frame(width: 190, height: 190)
                .scaleEffect(x: -1, y: 1)
                .opacity(flipped ? 1 : 0)
            }
            .saturation(badge.unlocked ? 1 : 0.45).opacity(badge.unlocked ? 1 : 0.75)
            .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .gesture(DragGesture()
                .onChanged { v in angle = dragStart + Double(v.translation.width) * 0.6 }
                .onEnded { _ in
                    withAnimation(.spring()) { angle = (angle / 180).rounded() * 180 }
                    dragStart = angle
                })
            .onTapGesture {
                withAnimation(.spring()) { angle += 180 }
                dragStart = angle
            }
            Text("拖动旋转 · 点按翻转").font(.caption).foregroundStyle(Theme.sub)
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text("徽章详情").font(.headline).foregroundStyle(Theme.text)
                    Text(detail).font(.subheadline).foregroundStyle(Theme.sub)
                    Divider().overlay(Theme.cardStroke)
                    HStack {
                        Text(badge.unlocked ? "已解锁" : "未解锁").foregroundStyle(Theme.text)
                        Spacer()
                        Text(badge.unlocked ? unlockDate : badge.progress).foregroundStyle(Theme.sub)
                    }.font(.subheadline)
                }
            }
            Spacer()
        }
        .padding(20)
        .background(Theme.sky)
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum SummaryKind { case week, month, total }

struct SummaryDetailView: View {
    let kind: SummaryKind
    @Environment(IQOSManager.self) private var m
    @State private var store = AppStore.shared
    @State private var selectedDay: String?
    var title: String { kind == .week ? "本周汇总" : kind == .month ? "本月汇总" : "累计汇总" }
    func count(on date: Date) -> Int {
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        return store.dayCounts()[df.string(from: date)] ?? 0
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if kind == .week { weekView }
                else if kind == .month { monthView }
                else { VStack(spacing: 18) { totalView; flavorCard(days: nil) } }
            }.padding(18)
        }
        .background(Theme.sky)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
    var weekView: some View {
        let days = (0..<7).reversed().map { Calendar.current.date(byAdding: .day, value: -$0, to: Date())! }
        let counts = days.map { count(on: $0) }
        let maxC = max(counts.max() ?? 1, 1)
        return VStack(spacing: 18) {
            Card {
                VStack(alignment: .leading, spacing: 14) {
                    Text("近7天").font(.headline).foregroundStyle(Theme.text)
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(Array(zip(days, counts)), id: \.0) { day, c in
                            VStack(spacing: 6) {
                                Text("\(c)").font(.caption).foregroundStyle(Theme.sub)
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(c > store.goal ? Color(red:0.66,green:0.44,blue:0.33).opacity(0.85) : Theme.gold.opacity(0.85))
                                    .frame(height: max(6, CGFloat(c) / CGFloat(maxC) * 130))
                                Text(day, format: .dateTime.weekday(.narrow)).font(.caption2).foregroundStyle(Theme.sub)
                            }.frame(maxWidth: .infinity)
                        }
                    }.frame(height: 175, alignment: .bottom)
                }
            }
            Card {
                VStack(spacing: 0) {
                    row("本周总根数", "\(counts.reduce(0,+))根")
                    Divider().overlay(Theme.cardStroke)
                    row("日均", String(format: "%.1f根", Double(counts.reduce(0,+)) / 7))
                    Divider().overlay(Theme.cardStroke)
                    row("本周花费", "¥\(Int(store.weekSpending))")
                    Divider().overlay(Theme.cardStroke)
                    row("达标天数", "\(counts.filter { $0 <= store.goal }.count)/7天")
                }
            }
            flavorCard(days: 7)
        }
    }
    var monthView: some View {
        let cal = Calendar.current
        let now = Date()
        let range = cal.range(of: .day, in: .month, for: now)!
        let first = cal.date(from: cal.dateComponents([.year, .month], from: now))!
        let lead = (cal.component(.weekday, from: first) + 5) % 7
        return VStack(spacing: 18) {
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text(now, format: .dateTime.year().month()).font(.headline).foregroundStyle(Theme.text)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                        ForEach(["一","二","三","四","五","六","日"], id: \.self) {
                            Text($0).font(.caption2).foregroundStyle(Theme.sub)
                        }
                        ForEach(0..<lead, id: \.self) { _ in Color.clear.frame(height: 42) }
                        ForEach(Array(range), id: \.self) { d in
                            let date = cal.date(byAdding: .day, value: d - 1, to: first)!
                            let c = count(on: date)
                            Button {
                                let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
                                selectedDay = df.string(from: date)
                            } label: {
                                VStack(spacing: 1) {
                                    Text("\(d)").font(.caption).fontWeight(.semibold)
                                    Text(c > 0 ? "\(c)根" : "·").font(.system(size: 9))
                                }
                                .frame(height: 42).frame(maxWidth: .infinity)
                                .background(RoundedRectangle(cornerRadius: 9)
                                    .fill(c == 0 ? Color.gray.opacity(0.08) :
                                          c > store.goal ? Color(red:0.66,green:0.44,blue:0.33).opacity(0.35) : Theme.gold.opacity(0.12 + Double(min(c, store.goal)) / Double(max(store.goal,1)) * 0.3)))
                                .foregroundStyle(Theme.text)
                            }.buttonStyle(.plain)
                        }
                    }
                    if let selectedDay {
                        let c = store.dayCounts()[selectedDay] ?? 0
                        Text("\(selectedDay)：\(c)根 · 花费 ¥\(String(format: "%.1f", store.spending(onDay: selectedDay, sticks: c)))\(c <= store.goal ? " · 达标" : " · 超标")")
                            .font(.subheadline).foregroundStyle(Theme.text)
                    }
                }
            }
            Card {
                VStack(spacing: 0) {
                    row("本月总根数", "\(store.monthCount())根")
                    Divider().overlay(Theme.cardStroke)
                    row("本月花费", "¥\(Int(store.monthSpending))")
                    Divider().overlay(Theme.cardStroke)
                    row("月预算", "¥\(Int(store.savingsAmount))")
                }
            }
            flavorCard(days: 31)
        }
    }
    var totalView: some View {
        let counts = store.dayCounts()
        let recorded = counts.values.reduce(0, +)
        return Card {
            VStack(spacing: 0) {
                row("设备累计", "\(m.puffCount ?? 0)根")
                Divider().overlay(Theme.cardStroke)
                row("记录天数", "\(counts.count)天")
                Divider().overlay(Theme.cardStroke)
                row("记录总根数", "\(recorded)根")
                Divider().overlay(Theme.cardStroke)
                row("日均", counts.isEmpty ? "--" : String(format: "%.1f根", Double(recorded) / Double(counts.count)))
                Divider().overlay(Theme.cardStroke)
                row("单日最高", "\(counts.values.max() ?? 0)根")
                Divider().overlay(Theme.cardStroke)
                row("单日最低", "\(counts.values.min() ?? 0)根")
                Divider().overlay(Theme.cardStroke)
                row("记录总花费", "¥\(Int(store.spending(sticks: recorded, since: nil)))")
            }
        }
    }
    var totalWithFlavor: some View { totalView }
    func flavorCard(days: Int?) -> some View {
        let items = store.flavorSummary(days: days)
        let total = max(items.reduce(0) { $0 + $1.1 }, 1)
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                Text("口味汇总").font(.headline).foregroundStyle(Theme.text)
                if items.isEmpty {
                    Text("暂无记录，之后抽的会按当前口味统计").font(.subheadline).foregroundStyle(Theme.sub)
                } else {
                    ForEach(items, id: \.0) { f, c in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(f).foregroundStyle(Theme.text)
                                Spacer()
                                Text("\(c)根 · \(c * 100 / total)%").foregroundStyle(Theme.sub)
                            }.font(.subheadline)
                            ProgressView(value: Double(c) / Double(total)).tint(Theme.gold)
                        }
                    }
                }
            }
        }
    }
    func row(_ t: String, _ v: String) -> some View {
        HStack { Text(t).foregroundStyle(Theme.text); Spacer(); Text(v).foregroundStyle(Theme.sub) }
            .padding(.vertical, 10)
    }
}

// MARK: - Health link (heart rate + sleep) & frequent places

/// Reads HealthKit heart-rate and sleep samples and relates them to stick
/// timestamps. Read-only; every failure path lands in an explanatory state.
@MainActor
@Observable
final class HealthLink {
    static let shared = HealthLink()
    enum State { case idle, loading, ready, unavailable, denied, noData, notConfigured }
    var state: State = .idle
    // Heart rate
    var hrBefore: Double?
    var hrAfter: Double?
    var hrRecovery: Double?
    var hrCurve: [(minute: Int, bpm: Double)] = []
    var hrSticksUsed = 0
    // Sleep
    var sleepNearAvg: Double?
    var sleepFarAvg: Double?
    var sleepNearNights = 0
    var sleepFarNights = 0
    var sleepStageLabel = "深睡"
    private let store = HKHealthStore()

    /// True once the user has answered the HealthKit prompt before, so the
    /// card may refresh silently instead of prompting on first appearance.
    var authorizationDetermined: Bool {
        guard let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return false }
        return store.authorizationStatus(for: hrType) != .notDetermined
    }

    func load(sticks: [Date]) async {
        // Requesting HealthKit without the usage description crashes the app;
        // it is added in Xcode (Info tab), not in this file.
        guard Bundle.main.object(forInfoDictionaryKey: "NSHealthShareUsageDescription") != nil else {
            state = .notConfigured; return
        }
        guard HKHealthStore.isHealthDataAvailable(),
              let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate),
              let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
        else { state = .unavailable; return }
        state = .loading
        do {
            try await store.requestAuthorization(toShare: [], read: [hrType, sleepType])
        } catch {
            state = .denied; return
        }
        let now = Date()
        let hrSamples = await quantitySamples(type: hrType,
            from: Calendar.current.date(byAdding: .day, value: -30, to: now)!, to: now)
        computeHeartRate(samples: hrSamples, sticks: sticks)
        let sleepSamples = await categorySamples(type: sleepType,
            from: Calendar.current.date(byAdding: .day, value: -60, to: now)!, to: now)
        computeSleep(samples: sleepSamples, sticks: sticks)
        state = (hrSticksUsed == 0 && sleepNearNights + sleepFarNights == 0) ? .noData : .ready
    }

    private func quantitySamples(type: HKQuantityType, from: Date, to: Date) async -> [HKQuantitySample] {
        await withCheckedContinuation { cont in
            let pred = HKQuery.predicateForSamples(withStart: from, end: to)
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
            let q = HKSampleQuery(sampleType: type, predicate: pred,
                                  limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, results, _ in
                cont.resume(returning: results as? [HKQuantitySample] ?? [])
            }
            store.execute(q)
        }
    }
    private func categorySamples(type: HKCategoryType, from: Date, to: Date) async -> [HKCategorySample] {
        await withCheckedContinuation { cont in
            let pred = HKQuery.predicateForSamples(withStart: from, end: to)
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
            let q = HKSampleQuery(sampleType: type, predicate: pred,
                                  limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, results, _ in
                cont.resume(returning: results as? [HKCategorySample] ?? [])
            }
            store.execute(q)
        }
    }

    private func computeHeartRate(samples: [HKQuantitySample], sticks: [Date]) {
        let unit = HKUnit.count().unitDivided(by: .minute())
        let points: [(Date, Double)] = samples.map { ($0.startDate, $0.quantity.doubleValue(for: unit)) }
        let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: Date())!
        let recent = sticks.filter { $0 > cutoff }
        func avg(_ stick: Date, _ lo: Double, _ hi: Double) -> Double? {
            let vals = points.filter {
                let m = $0.0.timeIntervalSince(stick) / 60
                return m >= lo && m < hi
            }.map { $0.1 }
            return vals.isEmpty ? nil : vals.reduce(0, +) / Double(vals.count)
        }
        var before: [Double] = [], after: [Double] = [], recovery: [Double] = []
        var buckets: [Int: [Double]] = [:]
        for stick in recent {
            if let b = avg(stick, -15, 0) { before.append(b) }
            if let a = avg(stick, 5, 20) { after.append(a) }
            if let r = avg(stick, 35, 45) { recovery.append(r) }
            for minute in stride(from: -15, through: 45, by: 5) {
                if let v = avg(stick, Double(minute), Double(minute + 5)) {
                    buckets[minute, default: []].append(v)
                }
            }
        }
        hrSticksUsed = after.count
        hrBefore = before.isEmpty ? nil : before.reduce(0, +) / Double(before.count)
        hrAfter = after.isEmpty ? nil : after.reduce(0, +) / Double(after.count)
        hrRecovery = recovery.isEmpty ? nil : recovery.reduce(0, +) / Double(recovery.count)
        hrCurve = buckets.keys.sorted().map { m in
            (minute: m, bpm: buckets[m]!.reduce(0, +) / Double(buckets[m]!.count))
        }
    }

    private func computeSleep(samples: [HKCategorySample], sticks: [Date]) {
        // Asleep stages only (exclude inBed=0, awake=2).
        let asleep = samples.filter { [1, 3, 4, 5].contains($0.value) }
        guard !asleep.isEmpty else { return }
        let hasDeep = asleep.contains { $0.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue }
        sleepStageLabel = hasDeep ? "深睡" : "睡眠总时长"
        // Cluster into nights: gap > 2h starts a new night.
        var nights: [(start: Date, minutes: Double)] = []
        var curStart: Date?
        var curEnd: Date?
        var curMinutes = 0.0
        func flush() {
            if let s = curStart { nights.append((start: s, minutes: curMinutes)) }
            curStart = nil; curEnd = nil; curMinutes = 0
        }
        for s in asleep {
            if let end = curEnd, s.startDate.timeIntervalSince(end) > 7200 { flush() }
            if curStart == nil { curStart = s.startDate }
            curEnd = max(curEnd ?? s.endDate, s.endDate)
            let counts = hasDeep
                ? s.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue
                : true
            if counts { curMinutes += s.endDate.timeIntervalSince(s.startDate) / 60 }
        }
        flush()
        var near: [Double] = [], far: [Double] = []
        for night in nights where night.minutes > 0 {
            guard let last = sticks.filter({ $0 < night.start }).max() else { continue }
            let gap = night.start.timeIntervalSince(last)
            if gap < 3600 { near.append(night.minutes) }
            else if gap >= 7200 && gap < 12 * 3600 { far.append(night.minutes) }
        }
        sleepNearNights = near.count
        sleepFarNights = far.count
        sleepNearAvg = near.isEmpty ? nil : near.reduce(0, +) / Double(near.count)
        sleepFarAvg = far.isEmpty ? nil : far.reduce(0, +) / Double(far.count)
    }
}

struct HeartRateCard: View {
    @State private var health = HealthLink.shared
    @State private var store = AppStore.shared
    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "抽后心率")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    switch health.state {
                    case .idle, .loading:
                        Text(health.state == .loading ? "正在读取健康数据…" : "连接 Apple 健康后，看每根烟前后的心率变化")
                            .font(.subheadline).foregroundStyle(Theme.sub)
                        if health.state == .idle {
                            Button("授权读取健康数据") {
                                Task { await health.load(sticks: store.stickLog()) }
                            }.tint(Theme.gold).fontWeight(.semibold)
                        }
                    case .unavailable:
                        Text("这台设备不支持健康数据").font(.subheadline).foregroundStyle(Theme.sub)
                    case .notConfigured:
                        Text("还差一步：在 Xcode 里给 App 加 HealthKit 能力和健康数据用途说明，重新安装后这里就能用了。")
                            .font(.subheadline).foregroundStyle(Theme.sub)
                    case .denied:
                        Text("健康数据未授权。可在 设置 → 健康 → 数据访问与设备 → StickLog 里打开心率和睡眠。")
                            .font(.subheadline).foregroundStyle(Theme.sub)
                    case .noData, .ready:
                        if health.hrSticksUsed == 0 {
                            Text("近 30 天没有能和抽烟时间对上的心率数据。戴着 Apple Watch 抽几根，过几天再来看。")
                                .font(.subheadline).foregroundStyle(Theme.sub)
                        } else {
                            HStack(spacing: 6) {
                                Text("抽前 \(Int((health.hrBefore ?? 0).rounded()))")
                                Image(systemName: "arrow.right").font(.caption)
                                Text("抽后 \(Int((health.hrAfter ?? 0).rounded())) bpm").fontWeight(.semibold)
                                if let r = health.hrRecovery {
                                    Text("· 约 40 分钟回落到 \(Int(r.rounded()))").foregroundStyle(Theme.sub)
                                }
                            }
                            .font(.subheadline).foregroundStyle(Theme.text)
                            if health.hrCurve.count >= 2 {
                                GeometryReader { geo in
                                    let vals = health.hrCurve.map { $0.bpm }
                                    let lo = (vals.min() ?? 0) - 3, hi = (vals.max() ?? 1) + 3
                                    Path { path in
                                        for (i, pt) in health.hrCurve.enumerated() {
                                            let x = geo.size.width * CGFloat(pt.minute + 15) / 60
                                            let y = geo.size.height * (1 - CGFloat((pt.bpm - lo) / max(hi - lo, 1)))
                                            if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                                            else { path.addLine(to: CGPoint(x: x, y: y)) }
                                        }
                                    }
                                    .stroke(Theme.gold, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                                }.frame(height: 64)
                                HStack {
                                    Text("抽前15分").font(.caption2).foregroundStyle(Theme.sub)
                                    Spacer()
                                    Text("抽烟").font(.caption2).foregroundStyle(Theme.sub)
                                    Spacer()
                                    Text("抽后45分").font(.caption2).foregroundStyle(Theme.sub)
                                }
                            }
                            Text("近 30 天 \(health.hrSticksUsed) 根的平均").font(.caption).foregroundStyle(Theme.sub)
                        }
                    }
                }
            }
        }
        .task {
            if health.state == .idle, health.authorizationDetermined {
                await health.load(sticks: store.stickLog())
            }
        }
    }
}

struct SleepLinkCard: View {
    @State private var health = HealthLink.shared
    var body: some View {
        VStack(spacing: 12) {
            SectionTitle(text: "睡前最后一支")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    switch health.state {
                    case .idle, .loading:
                        Text("读取睡眠数据后对比：睡前抽和没抽，\(health.sleepStageLabel)差多少")
                            .font(.subheadline).foregroundStyle(Theme.sub)
                    case .unavailable:
                        Text("这台设备不支持健康数据").font(.subheadline).foregroundStyle(Theme.sub)
                    case .notConfigured:
                        Text("还差一步：在 Xcode 里给 App 加 HealthKit 能力和健康数据用途说明，重新安装后这里就能用了。")
                            .font(.subheadline).foregroundStyle(Theme.sub)
                    case .denied:
                        Text("健康数据未授权。可在 设置 → 健康 → 数据访问与设备 → StickLog 里打开睡眠。")
                            .font(.subheadline).foregroundStyle(Theme.sub)
                    case .noData, .ready:
                        if health.sleepNearNights + health.sleepFarNights == 0 {
                            Text("还没有足够的睡眠记录可对比。戴着 Apple Watch 睡几晚再来看。")
                                .font(.subheadline).foregroundStyle(Theme.sub)
                        } else {
                            if let near = health.sleepNearAvg {
                                Text("睡前 1 小时内抽：\(health.sleepStageLabel)平均 \(Int(near.rounded())) 分钟（\(health.sleepNearNights) 晚）")
                                    .font(.subheadline).foregroundStyle(Theme.text)
                            }
                            if let far = health.sleepFarAvg {
                                Text("睡前 2 小时以上没抽：\(health.sleepStageLabel)平均 \(Int(far.rounded())) 分钟（\(health.sleepFarNights) 晚）")
                                    .font(.subheadline).foregroundStyle(Theme.text)
                            }
                            if health.sleepNearNights == 0 || health.sleepFarNights == 0 {
                                Text("两种情况都攒够几晚，对比才有意义。")
                                    .font(.caption).foregroundStyle(Theme.sub)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct PlacesCard: View {
    @State private var store = AppStore.shared
    @State private var labels: [String: String] =
        UserDefaults.standard.dictionary(forKey: "placeLabels") as? [String: String] ?? [:]

    /// ~200m grid clusters of recorded stick places.
    var clusters: [(key: String, lat: Double, lon: Double, count: Int)] {
        let places = UserDefaults.standard.array(forKey: "stickPlaces") as? [[Double]] ?? []
        var groups: [String: (lat: Double, lon: Double, count: Int)] = [:]
        for p in places where p.count >= 2 {
            let key = "\(Int((p[0] / 0.002).rounded())),\(Int((p[1] / 0.002).rounded()))"
            var g = groups[key] ?? (lat: 0, lon: 0, count: 0)
            g.lat += p[0]; g.lon += p[1]; g.count += 1
            groups[key] = g
        }
        return groups.map { (key: $0.key,
                             lat: $0.value.lat / Double($0.value.count),
                             lon: $0.value.lon / Double($0.value.count),
                             count: $0.value.count) }
            .sorted { $0.count > $1.count }
    }

    var body: some View {
        let _ = store.dataVersion  // re-render when new sticks are recorded
        let rows = clusters
        let total = max(rows.reduce(0) { $0 + $1.count }, 1)
        VStack(spacing: 12) {
            SectionTitle(text: "常抽地点")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    if rows.isEmpty {
                        Text("还没记录到抽烟地点。定位权限开着的话，之后每根会自动记，攒几天就能看排行。")
                            .font(.subheadline).foregroundStyle(Theme.sub)
                    } else {
                        ForEach(Array(rows.prefix(5).enumerated()), id: \.element.key) { idx, row in
                            if idx > 0 { Divider().overlay(Theme.cardStroke) }
                            HStack(spacing: 10) {
                                Text("\(idx + 1)").font(.headline).monospacedDigit()
                                    .foregroundStyle(Theme.gold).frame(width: 24)
                                Text(labels[row.key] ?? "定位中…")
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(row.count) 根 · \(Int((Double(row.count) / Double(total) * 100).rounded()))%")
                                    .font(.subheadline).foregroundStyle(Theme.sub)
                            }
                            .padding(.vertical, 4)
                        }
                        Text("仅统计记录到位置的根数，历史无位置的不计")
                            .font(.caption).foregroundStyle(Theme.sub)
                    }
                }
            }
        }
        .onAppear {
            labels = UserDefaults.standard.dictionary(forKey: "placeLabels") as? [String: String] ?? [:]
        }
        .task { await geocodeMissing(rows: rows) }
    }

    func geocodeMissing(rows: [(key: String, lat: Double, lon: Double, count: Int)]) async {
        for row in rows.prefix(5) where labels[row.key] == nil {
            let loc = CLLocation(latitude: row.lat, longitude: row.lon)
            if let place = try? await CLGeocoder().reverseGeocodeLocation(loc).first {
                let name = [place.locality, place.subLocality, place.name]
                    .compactMap { $0 }.joined(separator: " ")
                if !name.isEmpty {
                    labels[row.key] = name
                    UserDefaults.standard.set(labels, forKey: "placeLabels")
                }
            }
        }
    }
}
