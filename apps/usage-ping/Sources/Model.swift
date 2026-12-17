import AppKit
import ServiceManagement
import UserNotifications

enum Tool: String, CaseIterable, Codable {
    case claude, codex, gemini
    var name: String { rawValue.capitalized }
}

enum BarStyle: String, CaseIterable {
    case icon, time, bars
    var name: String {
        switch self {
        case .icon: "Icon"
        case .time: "Time left"
        case .bars: "Bars"
        }
    }
}

/// config.json, written by the usage-ping script.
struct Config: Codable, Equatable {
    var enabled = false
    var start = 6
    var end = 24
    var tools = Tool.allCases
}

/// state.json, written by the usage-ping script.
struct SavedState: Codable, Equatable {
    struct Window: Codable, Equatable {
        var reset: Double?
        var next: Double?
        var error: String?
        var pinged: Double?
    }
    struct NextRun: Codable, Equatable {
        var at: Double
        var tool: Tool
    }
    var claude: Window?
    var codex: Window?
    var gemini: Window?
    var timer: NextRun?

    subscript(tool: Tool) -> Window {
        switch tool {
        case .claude: claude ?? Window()
        case .codex: codex ?? Window()
        case .gemini: gemini ?? Window()
        }
    }
}

/// Output of `usage-ping status --json`.
struct LiveStatus: Codable {
    struct Usage: Codable {
        var used: Double?
        var reset: Double?
        var week: Double?
        var week_reset: Double?
        var error: String?
    }
    var usage: [String: Usage]
    var timer_ok: Bool
    var wake_hour: Int?
}

/// Shows what the script saved and passes every change to it. The script and
/// launchd do the pinging, so quitting this app changes nothing.
@MainActor
final class Model: ObservableObject {
    nonisolated static let home = FileManager.default.homeDirectoryForCurrentUser
    nonisolated static let script = home.appending(path: ".claude/bin/usage-ping")
    nonisolated static let folder = home.appending(path: ".local/state/usage-ping")

    @Published var config = Config()
    @Published var state = SavedState()
    @Published var live: LiveStatus?
    @Published var now = Date()
    @Published var problem: String?
    @Published var testing: Set<Tool> = []
    @Published var changing = 0
    @Published var opensAtLogin = SMAppService.mainApp.status == .enabled
    @Published var notifies = UserDefaults.standard.object(forKey: "notifies") as? Bool ?? true
    @Published var barStyle = BarStyle(rawValue: UserDefaults.standard.string(forKey: "barStyle") ?? "") ?? .bars

    private var liveReadAt = Date.distantPast
    private var readingLive = false
    private var loadedOnce = false
    private let commands = DispatchQueue(label: "usage-ping.commands", qos: .utility)
    private let reads = DispatchQueue(label: "usage-ping.reads", qos: .utility)

    // MARK: Reading

    /// Reads two small local files.
    func reload() {
        now = Date()
        guard changing == 0 else { return }
        let before = state
        if let saved: Config = Self.read("config.json"), saved != config { config = saved }
        if let saved: SavedState = Self.read("state.json"), saved != state { state = saved }
        if loadedOnce, notifies, config.enabled {
            for tool in config.tools where before[tool].error == nil {
                if let error = state[tool].error { notify(tool, error) }
            }
        }
        loadedOnce = true
        if timerLost, state.timer != before.timer { readLive(only: []) }  // booked again since
    }

    private static func read<T: Decodable>(_ name: String) -> T? {
        guard let data = try? Data(contentsOf: folder.appending(path: name)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    /// Asks the tools for their usage, which starts each one for a few seconds.
    /// Only runs when the panel opens, or for what a change affected.
    func readLive(only tools: [Tool]? = nil) {
        if tools == nil {
            guard !readingLive, Date().timeIntervalSince(liveReadAt) > 60 else { return }
            readingLive = true
        }
        let filter = tools.map { ["--only", $0.map(\.rawValue).joined(separator: ",")] } ?? []
        reads.async {
            let result = Self.runScript(["status", "--json"] + filter)
            DispatchQueue.main.async {
                if tools == nil {
                    self.readingLive = false
                }
                if var status = try? JSONDecoder().decode(LiveStatus.self, from: Data(result.output.utf8)) {
                    if tools == nil {
                        self.liveReadAt = Date()
                    } else {
                        status.usage.merge(self.live?.usage ?? [:]) { new, _ in new }
                    }
                    self.live = status
                } else {
                    self.problem = result.message
                }
                self.reload()
            }
        }
    }

    func window(_ tool: Tool) -> SavedState.Window { state[tool] }
    func usage(_ tool: Tool) -> LiveStatus.Usage? { live?.usage[tool.rawValue] }

    /// When the open window ends, or nil when none is open.
    func reset(_ tool: Tool) -> Date? {
        guard let stamp = usage(tool)?.reset ?? state[tool].reset else { return nil }
        // A reset read before the last rollover is in the past; the saved one is newer.
        let latest = Date(timeIntervalSince1970: max(stamp, state[tool].reset ?? 0))
        return latest > now ? latest : nil
    }

    var failed: Bool { config.enabled && config.tools.contains { state[$0].error != nil } }
    var timerLost: Bool { config.enabled && live?.timer_ok == false }
    var wakes: Bool { live?.wake_hour != nil }

    // MARK: Changing

    func setEnabled(_ on: Bool) {
        config.enabled = on
        change([on ? "on" : "off"])
    }

    func setTool(_ tool: Tool, _ on: Bool) {
        config.tools = Tool.allCases.filter { $0 == tool ? on : config.tools.contains($0) }
        saveConfig(reading: on ? [tool] : [])
    }

    func setHours(start: Int? = nil, end: Int? = nil) {
        config.start = start ?? config.start
        config.end = end ?? config.end
        saveConfig()
        if start != nil, wakes { setWake(true) }  // the wake time follows the start hour
    }

    func setWake(_ on: Bool) {
        change(["wake", on ? "on" : "off"])
    }

    private func saveConfig(reading tools: [Tool] = []) {
        change(["config", "--start", "\(config.start)", "--end", "\(config.end)",
                "--only", config.tools.map(\.rawValue).joined(separator: ",")], reading: tools)
    }

    func testPing(_ tool: Tool) {
        testing.insert(tool)
        change(["ping", "--only", tool.rawValue], reading: [tool]) { self.testing.remove(tool) }
    }

    /// Runs changes one at a time, then shows what was really saved.
    private func change(_ arguments: [String], reading tools: [Tool] = [], done: @escaping () -> Void = {}) {
        changing += 1
        problem = nil
        commands.async {
            let result = Self.runScript(arguments)
            DispatchQueue.main.async {
                self.changing -= 1
                // A failed ping is shown on its own row, a cancelled password needs no message.
                if result.code != 0, arguments[0] != "ping", !result.message.contains("(-128)") {
                    self.problem = result.message
                }
                done()
                self.reload()
                self.readLive(only: tools)
            }
        }
    }

    func setNotifies(_ on: Bool) {
        notifies = on
        UserDefaults.standard.set(on, forKey: "notifies")
        if on { askToNotify() }
    }

    func setBarStyle(_ style: BarStyle) {
        barStyle = style
        UserDefaults.standard.set(style.rawValue, forKey: "barStyle")
    }

    func setOpensAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            problem = "Open at login not changed: \(error.localizedDescription)"
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    func openLog() {
        NSWorkspace.shared.open(Self.folder.appending(path: "usage-ping.log"))
    }

    // MARK: Notifications

    func askToNotify() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func notify(_ tool: Tool, _ error: String) {
        let content = UNMutableNotificationContent()
        content.title = "\(tool.name) ping failed"
        content.body = String(error.prefix(150))
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: tool.rawValue, content: content, trigger: nil))
    }

    // MARK: Script

    struct Result {
        var code: Int32
        var output: String
        var message: String
    }

    nonisolated static func runScript(_ arguments: [String]) -> Result {
        guard FileManager.default.fileExists(atPath: script.path) else {
            return Result(code: 1, output: "", message: "The usage-ping script is missing. Run apps/usage-ping/install.sh again.")
        }
        let process = Process(), out = Pipe(), err = Pipe()
        process.executableURL = URL(filePath: "/usr/bin/python3")
        process.arguments = [script.path] + arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = out
        process.standardError = err
        do { try process.run() } catch {
            return Result(code: 1, output: "", message: error.localizedDescription)
        }
        // The script prints far less than a pipe holds, so reading in turn cannot block.
        let output = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let errors = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        let message = (errors.isEmpty ? output : errors).trimmingCharacters(in: .whitespacesAndNewlines)
        return Result(code: process.terminationStatus, output: output, message: message)
    }
}

func timeLeft(_ date: Date, from now: Date) -> String {
    let minutes = max(0, Int((date.timeIntervalSince(now) / 60).rounded()))
    return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
}

func hourName(_ hour: Int) -> String {
    switch hour {
    case 0, 24: "midnight"
    case 12: "noon"
    default: "\(hour % 12) \(hour < 12 ? "AM" : "PM")"
    }
}
