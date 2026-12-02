import SwiftUI
import PhotosUI
import CoreLocation

struct ContentView: View {
    @State private var selectedTab: AppTab = .schedule

    var body: some View {
        TabView(selection: $selectedTab) {
            ScheduleView()
                .tag(AppTab.schedule)
                .tabItem {
                    Label(AppTab.schedule.title, systemImage: AppTab.schedule.icon)
                }

            PeriodSettingsView()
                .tag(AppTab.times)
                .tabItem {
                    Label(AppTab.times.title, systemImage: AppTab.times.icon)
                }

            TodoView()
                .tag(AppTab.todos)
                .tabItem {
                    Label(AppTab.todos.title, systemImage: AppTab.todos.icon)
                }

            DeviceView()
                .tag(AppTab.device)
                .tabItem {
                    Label(AppTab.device.title, systemImage: AppTab.device.icon)
                }

            AboutView()
                .tag(AppTab.about)
                .tabItem {
                    Label(AppTab.about.title, systemImage: AppTab.about.icon)
                }
        }
        .preferredColorScheme(.light)
    }
}

private enum AppTab: CaseIterable {
    case schedule, times, todos, device, about

    var title: String {
        switch self {
        case .schedule: "课表"
        case .times: "时间"
        case .todos: "待办"
        case .device: "设备"
        case .about: "关于"
        }
    }

    var icon: String {
        switch self {
        case .schedule: "calendar"
        case .times: "clock.fill"
        case .todos: "checklist"
        case .device: "antenna.radiowaves.left.and.right"
        case .about: "info.circle"
        }
    }
}

private struct TodoView: View {
    @EnvironmentObject private var settings: ScheduleSettingsStore

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "待办事项", subtitle: "最多三条，将显示在墨水屏右下角")
            VStack(spacing: 0) {
                ForEach(settings.todos.indices, id: \.self) { index in
                    HStack(spacing: 12) {
                        Image(systemName: "square")
                            .foregroundStyle(.secondary)
                        TextField("待办 \(index + 1)", text: Binding(
                            get: { settings.todos[index] },
                            set: { settings.todos[index] = String($0.prefix(12)) }
                        ))
                    }
                    .frame(minHeight: 58)
                    if index != settings.todos.indices.last { Divider().padding(.leading, 32) }
                }
            }
            .padding(.horizontal, 18)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, 16)
            Spacer()
        }
    }
}

private struct ScheduleView: View {
    @EnvironmentObject private var settings: ScheduleSettingsStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedDay = Self.todayIndex

    private static var todayIndex: Int {
        let weekday = Calendar.current.component(.weekday, from: Date())
        return min((weekday + 5) % 7, 4)
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "电子课表", subtitle: settings.timetable.className)

            dayPicker
                .padding(.horizontal, 20)
                .padding(.bottom, 16)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(settings.periods.indices, id: \.self) { index in
                        CourseRow(
                            period: settings.periods[index],
                            course: courseBinding(at: index)
                        )

                        if index != settings.periods.indices.last {
                            Divider().padding(.leading, 56)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            selectedDay = Self.todayIndex
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                selectedDay = Self.todayIndex
            }
        }
    }

    private var dayPicker: some View {
        Picker("星期", selection: $selectedDay) {
            ForEach(0..<5, id: \.self) { index in
                Text(["一", "二", "三", "四", "五"][index])
                    .tag(index)
                    .accessibilityLabel(Timetable.weekdays[index])
            }
        }
        .pickerStyle(.segmented)
        .frame(height: 48)
        .accessibilityLabel("选择星期")
    }

    private func courseBinding(at index: Int) -> Binding<String> {
        Binding(
            get: { settings.timetable.days[selectedDay][index] },
            set: { settings.timetable.days[selectedDay][index] = String($0.prefix(6)) }
        )
    }
}

private struct CourseRow: View {
    let period: ClassPeriod
    @Binding var course: String

    var body: some View {
        HStack(spacing: 14) {
            Text("\(period.number)")
                .font(.title3.weight(.bold))
                .frame(width: 28, alignment: .leading)

            Text(period.timeText)
                .font(.system(size: 16, weight: .regular, design: .rounded))
                .foregroundStyle(.secondary)
                .monospacedDigit()

            Spacer(minLength: 8)

            TextField("课程", text: $course)
                .multilineTextAlignment(.trailing)
                .font(.title3.weight(.medium))
                .textInputAutocapitalization(.never)
                .frame(minWidth: 72, maxWidth: 130)
        }
        .frame(minHeight: 67)
        .contentShape(Rectangle())
    }
}

private struct PeriodSettingsView: View {
    @EnvironmentObject private var settings: ScheduleSettingsStore

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "上课时间", subtitle: "每节课按 40 分钟计算")

            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 0) {
                        ForEach(settings.periods.indices, id: \.self) { index in
                            HStack {
                                Text("第 \(index + 1) 节")
                                    .font(.body.weight(.semibold))
                                Spacer()
                                DatePicker(
                                    "",
                                    selection: Binding(
                                        get: { settings.periods[index].startDate },
                                        set: { settings.setStart($0, period: index) }
                                    ),
                                    displayedComponents: .hourAndMinute
                                )
                                .labelsHidden()
                            }
                            .frame(minHeight: 54)

                            if index != settings.periods.indices.last { Divider() }
                        }
                    }
                    .padding(.horizontal, 18)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    VStack(spacing: 0) {
                        Toggle("睡眠模式", isOn: $settings.sleepModeEnabled)
                            .font(.body.weight(.semibold))
                            .frame(minHeight: 56)

                        Divider()

                        Toggle("课程提醒", isOn: Binding(
                            get: { settings.notificationsEnabled },
                            set: { settings.setNotificationsEnabled($0) }
                        ))
                        .font(.body.weight(.semibold))
                        .frame(minHeight: 56)

                        Divider()

                        Button {
                            settings.applyFortyTenSequence()
                        } label: {
                            Label("按 40 分钟上课、10 分钟课间排列", systemImage: "arrow.triangle.2.circlepath")
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .frame(minHeight: 56)
                        }
                    }
                    .padding(.horizontal, 18)
                    .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    if !settings.status.isEmpty {
                        Text(settings.status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
    }
}

private struct DeviceView: View {
    @EnvironmentObject private var bluetooth: BluetoothStore
    @EnvironmentObject private var settings: ScheduleSettingsStore
    @State private var photoItem: PhotosPickerItem?
    @StateObject private var location = WeatherLocationProvider()

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "墨水屏设备", subtitle: bluetooth.connectedName ?? "Quote/0")

            ScrollView {
                VStack(spacing: 16) {
                    statusCard

                    if !bluetooth.isReady {
                        discoveryCard
                    } else {
                        syncCard
                    }

                    breakScreenCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .onChange(of: photoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    settings.setBreakImage(data)
                }
            }
        }
    }

    private var statusCard: some View {
        HStack(spacing: 14) {
            Image(systemName: bluetooth.isReady ? "checkmark.circle.fill" : "antenna.radiowaves.left.and.right")
                .font(.system(size: 28))
                .foregroundStyle(bluetooth.isReady ? Color.green : Color.indigo)

            VStack(alignment: .leading, spacing: 4) {
                Text(bluetooth.isReady ? "设备已连接" : "连接电子课表")
                    .font(.headline)
                Text(bluetooth.message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if let level = bluetooth.batteryLevel {
                Label("\(level)%", systemImage: level <= 20 ? "battery.25" : "battery.75")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(level <= 20 ? Color.red : Color.primary)
            }
        }
        .padding(18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var discoveryCard: some View {
        VStack(spacing: 0) {
            ForEach(bluetooth.devices) { device in
                Button { bluetooth.connect(device) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(device.name).font(.body.weight(.semibold))
                            Text("信号 \(device.signal) dBm").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                    .frame(minHeight: 58)
                }
                .buttonStyle(.plain)
                Divider()
            }

            Button {
                bluetooth.isScanning ? bluetooth.stopScan() : bluetooth.scan()
            } label: {
                HStack {
                    if bluetooth.isScanning { ProgressView().padding(.trailing, 4) }
                    Label(bluetooth.isScanning ? "停止查找" : "查找附近设备",
                          systemImage: bluetooth.isScanning ? "stop.fill" : "magnifyingglass")
                    Spacer()
                }
                .frame(minHeight: 58)
            }
            .disabled(bluetooth.isConnecting)
        }
        .padding(.horizontal, 18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var syncCard: some View {
        VStack(spacing: 14) {
            if bluetooth.isSending {
                ProgressView(value: bluetooth.progress)
                Text("\(Int(bluetooth.progress * 100))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Button {
                bluetooth.sync(settings.timetable, periods: settings.periods,
                               sleepModeEnabled: settings.sleepModeEnabled,
                               todos: settings.todos, wifiSSID: settings.wifiSSID,
                               wifiPassword: settings.wifiPassword,
                               latitude: settings.weatherLatitude,
                               longitude: settings.weatherLongitude,
                               breakImageData: settings.breakImageData)
            } label: {
                Label(bluetooth.didSync ? "再次同步" : "同步到电子课表", systemImage: "arrow.up.arrow.down")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 14))
            .disabled(bluetooth.isSending)

            Button("断开连接", role: .destructive) { bluetooth.disconnect() }
                .disabled(bluetooth.isSending)
        }
        .padding(18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var weatherCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("天气更新", systemImage: "cloud.sun")
                .font(.headline)
            HStack {
                TextField("纬度", value: $settings.weatherLatitude, format: .number.precision(.fractionLength(4)))
                    .keyboardType(.numbersAndPunctuation)
                TextField("经度", value: $settings.weatherLongitude, format: .number.precision(.fractionLength(4)))
                    .keyboardType(.numbersAndPunctuation)
            }
            HStack(spacing: 10) {
                Button {
                    location.request { coordinate in
                        settings.weatherLatitude = coordinate.latitude
                        settings.weatherLongitude = coordinate.longitude
                    }
                } label: {
                    Label(location.isLocating ? "定位中" : "自动定位",
                          systemImage: location.isLocating ? "location.fill" : "location")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(location.isLocating)

                Button {
                    bluetooth.syncWeather(latitude: settings.weatherLatitude,
                                          longitude: settings.weatherLongitude)
                } label: {
                    if bluetooth.isWeatherSyncing {
                        ProgressView().frame(maxWidth: .infinity)
                    } else {
                        Label("同步天气", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(!bluetooth.isReady || bluetooth.isSending || bluetooth.isWeatherSyncing)
            }
            if !location.status.isEmpty {
                Text(location.status)
                    .font(.footnote)
                    .foregroundStyle(location.failed ? Color.red : Color.secondary)
            }
            Text("蓝牙连接期间，iPhone 每分钟自动同步一次天气。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .textFieldStyle(.roundedBorder)
        .padding(18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var breakScreenCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("课间屏保", systemImage: "photo")
                .font(.headline)

            Text(settings.breakImageData == nil ? "当前使用内置屏保" : "已选择自定义图片")
                .font(.footnote)
                .foregroundStyle(.secondary)

            HStack {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label("选择图片", systemImage: "photo.on.rectangle")
                }
                Spacer()
                if settings.breakImageData != nil {
                    Button("恢复默认", role: .destructive) { settings.setBreakImage(nil) }
                }
            }
        }
        .padding(18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

@MainActor
private final class WeatherLocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var isLocating = false
    @Published var status = ""
    @Published var failed = false
    private let manager = CLLocationManager()
    private var completion: ((CLLocationCoordinate2D) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func request(completion: @escaping (CLLocationCoordinate2D) -> Void) {
        self.completion = completion
        failed = false; isLocating = true; status = "正在识别当前位置…"
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse: manager.requestLocation()
        default:
            isLocating = false; failed = true; status = "定位权限未开启，请在系统设置中允许定位。"
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard isLocating else { return }
        if manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse {
            manager.requestLocation()
        } else if manager.authorizationStatus != .notDetermined {
            isLocating = false; failed = true; status = "定位权限未开启，请在系统设置中允许定位。"
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coordinate = locations.last?.coordinate else { return }
        completion?(coordinate); completion = nil; isLocating = false; failed = false
        status = String(format: "已定位：%.4f, %.4f", coordinate.latitude, coordinate.longitude)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        completion = nil; isLocating = false; failed = true; status = "定位失败，请稍后重试。"
    }
}

private struct AboutView: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "关于电子课表", subtitle: "让每天的课程安排清晰可见")

            ScrollView {
                VStack(spacing: 18) {
                    appIdentity
                    information

                    Text("Powered by BrightWeb Dev Team")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.top, 6)
                        .padding(.bottom, 24)
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var appIdentity: some View {
        VStack(spacing: 14) {
            Image(systemName: "rectangle.grid.3x2.fill")
                .font(.system(size: 42, weight: .semibold))
                .foregroundStyle(Color.teal)
                .frame(width: 82, height: 82)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))

            Text("电子课表")
                .font(.title2.weight(.bold))

            Text("为 Quote/0 墨水屏设计的课程管理工具，可编辑每周课表、设置上课时间，并通过蓝牙同步到设备。")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 22)
    }

    private var information: some View {
        VStack(spacing: 0) {
            infoRow(icon: "display", title: "适配设备", value: "Quote/0")
            Divider().padding(.leading, 50)
            infoRow(icon: "iphone", title: "运行平台", value: "iOS 17+")
            Divider().padding(.leading, 50)
            infoRow(icon: "number", title: "版本", value: "\(version) (\(build))")
        }
        .padding(.horizontal, 18)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func infoRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .foregroundStyle(Color.teal)
                .frame(width: 28)
            Text(title)
                .font(.body.weight(.medium))
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
        }
        .frame(minHeight: 56)
    }
}

private struct PageHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 5) {
            Text(title)
                .font(.system(size: 28, weight: .bold))
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .padding(.bottom, 18)
    }
}

#Preview {
    ContentView()
        .environmentObject(BluetoothStore())
        .environmentObject(ScheduleSettingsStore())
}
