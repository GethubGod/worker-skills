import SwiftUI

struct Panel: View {
    @ObservedObject var model: Model
    @State var showsSettings = false
    @State var expanded: Tool?
    @Environment(\.colorScheme) private var colorScheme

    static let cornerRadius: CGFloat = 13  // same as system menus

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showsSettings { settings } else { main }
        }
        .frame(width: 330)
        .fixedSize()
        .font(.system(size: 13))
        .monospacedDigit()
        .toggleStyle(.switch)
        // System menus are a little lighter than plain glass. Measured against NSMenu.
        .background(.white.opacity(colorScheme == .dark ? 0.03 : 0.7), in: .rect(cornerRadius: Self.cornerRadius))
    }

    // MARK: Main page

    @ViewBuilder private var main: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Usage Ping").fontWeight(.semibold)
                Text(summary)
                    .foregroundStyle(problem ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            toggle("Usage Ping", model.config.enabled, model.setEnabled)
        }
        .section()
        Divider()
        VStack(spacing: 0) {
            ForEach(Tool.allCases, id: \.self) { tool in
                ToolRow(model: model, tool: tool, expanded: expanded == tool) {
                    expanded = expanded == tool ? nil : tool
                }
            }
        }
        .padding(.vertical, 4)
        Divider()
        HStack {
            Button { showsSettings = true } label: {
                Label("Settings", systemImage: "gearshape").contentShape(Rectangle())
            }
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }.foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .section()
    }

    private var problem: Bool { model.problem != nil || model.timerLost }

    private var summary: String {
        if let problem = model.problem { return problem }
        if !model.config.enabled { return "Off. Windows will not reopen when they end." }
        if model.changing > 0 { return "Updating" }
        if model.timerLost { return "The timer stopped. Switch off and on again." }
        guard !model.config.tools.isEmpty else { return "No tools selected" }
        guard let next = model.state.timer else { return "Checking windows" }
        let date = Date(timeIntervalSince1970: next.at)
        guard date > model.now else { return "Checking windows" }
        let time = date.formatted(date: .omitted, time: .shortened)
        if Calendar.current.isDate(date, inSameDayAs: model.now) { return "Next ping \(time), \(next.tool.name)" }
        return "Next ping tomorrow, \(time)"
    }

    // MARK: Settings page

    @ViewBuilder private var settings: some View {
        HStack(spacing: 10) {
            Button { showsSettings = false } label: {
                Image(systemName: "chevron.left").frame(width: 16, height: 16).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
            Text("Settings").fontWeight(.semibold)
            Spacer()
        }
        .section()
        Divider()
        VStack(spacing: 0) {
            ForEach(Tool.allCases, id: \.self) { tool in
                setting("Ping \(tool.name)") {
                    toggle("Ping \(tool.name)", model.config.tools.contains(tool)) { model.setTool(tool, $0) }
                }
            }
        }
        .section()
        Divider()
        VStack(spacing: 0) {
            setting("Active") {
                hours("Start", model.config.start, Array(0..<model.config.end)) { model.setHours(start: $0) }
                Text("to")
                hours("Stop", model.config.end, Array(model.config.start + 1...24)) { model.setHours(end: $0) }
            }
            setting("Wake Mac at \(wakeTime)", note: "Asks for your Mac password") {
                toggle("Wake Mac", model.wakes, model.setWake).disabled(model.live == nil)
            }
            setting("Notify me if a ping fails") { toggle("Notify", model.notifies, model.setNotifies) }
            setting("Open at login") { toggle("Open at login", model.opensAtLogin, model.setOpensAtLogin) }
            setting("Menu bar shows") {
                Picker("Menu bar shows", selection: Binding(get: { model.barStyle }, set: model.setBarStyle)) {
                    ForEach(BarStyle.allCases, id: \.self) { Text($0.name) }
                }
                .labelsHidden().fixedSize()
            }
            if let problem = model.problem {
                Text(problem).foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .section()
        Divider()
        HStack {
            Button("Open log", action: model.openLog)
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
        }
        .section()
    }

    private var wakeTime: String {
        let hour = model.live?.wake_hour ?? model.config.start
        return "\(hour % 12 == 0 ? 12 : hour % 12):01 \(hour < 12 ? "AM" : "PM")"
    }

    private func setting(_ title: String, note: String? = nil, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                if let note { Text(note).foregroundStyle(.secondary) }
            }
            Spacer()
            control()
        }
        .frame(minHeight: 34)
    }

    private func hours(_ title: String, _ value: Int, _ options: [Int], _ set: @escaping @MainActor (Int) -> Void) -> some View {
        Picker(title, selection: Binding(get: { value }, set: { set($0) })) {
            ForEach(options, id: \.self) { Text(hourName($0)) }
        }
        .labelsHidden().fixedSize()
    }
}

private struct ToolRow: View {
    @ObservedObject var model: Model
    let tool: Tool
    let expanded: Bool
    let tap: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var on: Bool { model.config.tools.contains(tool) }
    private var error: String? { on && model.config.enabled ? model.window(tool).error : nil }
    private var usage: LiveStatus.Usage? { model.usage(tool) }

    var body: some View {
        Button(action: tap) {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(tool.name).fontWeight(.semibold)
                    Spacer()
                    Text(headline).foregroundStyle(
                        error != nil ? AnyShapeStyle(.red) : on ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                }
                if let error {
                    Text(error).lineLimit(3).foregroundStyle(.secondary)
                    if let next = model.window(tool).next {
                        Text("Retrying after \(clock(next))").foregroundStyle(.secondary)
                    }
                } else if on {
                    meter
                    HStack {
                        Text(usedText)
                        Spacer()
                        if let reset = model.reset(tool) { Text("resets \(clock(reset.timeIntervalSince1970))") }
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(expanded ? "Hides details" : "Shows details")
        if expanded { details }
    }

    private var headline: String {
        if !on { return "Not pinged" }
        if error != nil { return "Last ping failed" }
        guard let reset = model.reset(tool) else { return "No open window" }
        return "\(timeLeft(reset, from: model.now)) left"
    }

    private var usedText: String {
        if let used = usage?.used { return "\(Int(used))% used" }
        return model.live == nil ? "Reading usage" : "Usage not available"
    }

    private var meter: some View {
        GeometryReader { space in
            let used = min(max((usage?.used ?? 0) / 100, 0), 1)
            Capsule().fill(colorScheme == .dark ? .white.opacity(0.2) : .black.opacity(0.1))
            if usage?.used != nil {
                Capsule().fill(.blue).frame(width: max(3, space.size.width * used))
            }
        }
        .frame(height: 5)
    }

    private var details: some View {
        VStack(spacing: 8) {
            if on {
                detail("This week", weekText)
            }
            detail("Last ping", model.window(tool).pinged.map(clock) ?? "None recorded")
            HStack {
                Button(model.testing.contains(tool) ? "Sending" : "Send test ping") { model.testPing(tool) }
                    .disabled(model.testing.contains(tool))
                Spacer()
                Text("Keep rolling").foregroundStyle(.secondary)
                toggle("Keep \(tool.name) rolling", on) { model.setTool(tool, $0) }
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }

    private var weekText: String {
        guard let week = usage?.week else { return model.live == nil ? "Reading usage" : "Not available" }
        guard let reset = usage?.week_reset else { return "\(Int(week))% used" }
        let day = Date(timeIntervalSince1970: reset).formatted(.dateTime.weekday(.abbreviated).hour())
        return "\(Int(week))% used, resets \(day)"
    }

    private func detail(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value)
        }
    }

    private func clock(_ stamp: Double) -> String {
        let date = Date(timeIntervalSince1970: stamp)
        let time = date.formatted(date: .omitted, time: .shortened)
        // A bare time would be read as today.
        if date > model.now || Calendar.current.isDate(date, inSameDayAs: model.now) { return time }
        return date.formatted(.dateTime.weekday(.abbreviated)) + " " + time
    }
}

@MainActor
private func toggle(_ title: String, _ value: Bool, _ set: @escaping @MainActor (Bool) -> Void) -> some View {
    Toggle(title, isOn: Binding(get: { value }, set: { set($0) })).labelsHidden().controlSize(.small)
}

private extension View {
    func section() -> some View { padding(.horizontal, 14).padding(.vertical, 12) }
}
