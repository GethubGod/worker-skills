import Combine
import SwiftUI

@main
enum UsagePing {
    @MainActor static let delegate = AppDelegate()

    @MainActor static func main() {
        NSApplication.shared.delegate = delegate
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = Model()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var panel: KeyPanel?
    private var outsideClicks: Any?
    private var changes: AnyCancellable?
    private var refresh: Timer?
    private var folderWatch: DispatchSourceFileSystemObject?
    private var drawn = ""
    private var closedAt = Date.distantPast

    func applicationDidFinishLaunching(_ notification: Notification) {
        item.button?.target = self
        item.button?.action = #selector(togglePanel)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])

        if !UserDefaults.standard.bool(forKey: "launchedBefore") {
            UserDefaults.standard.set(true, forKey: "launchedBefore")
            model.setOpensAtLogin(true)
            model.askToNotify()
        }
        model.reload()
        drawItem()
        changes = model.objectWillChange.sink { [weak self] in
            DispatchQueue.main.async { self?.drawItem() }
        }
        watchFolder()
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.reload() }
        }
    }

    // MARK: Staying current

    /// The script replaces its files when something changes, which shows up here
    /// at once, so the timer below only has to move the clock.
    private func watchFolder() {
        let folder = open(Model.folder.path, O_EVTONLY)
        guard folder >= 0 else { return }
        let watch = DispatchSource.makeFileSystemObjectSource(fileDescriptor: folder, eventMask: .write, queue: .main)
        watch.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.model.reload() } }
        watch.setCancelHandler { close(folder) }
        watch.resume()
        folderWatch = watch
    }

    /// Wakes only when something on screen can change. Minutes show in the panel
    /// and the "Time left" style, a bar loses one pixel every 8 minutes, and the
    /// icon or a menu bar without open windows stays the same.
    private func scheduleRefresh() {
        let anyOpen = model.config.tools.contains { model.reset($0) != nil }
        let seconds: TimeInterval? = if panel != nil { 60 } else {
            switch model.barStyle {
            case .time where anyOpen && model.config.enabled: 60
            case .bars where anyOpen: 480
            default: nil
            }
        }
        guard refresh?.timeInterval != seconds else { return }
        refresh?.invalidate()
        refresh = nil
        guard let seconds else { return }
        refresh = Timer.scheduledTimer(withTimeInterval: seconds, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.now = Date() }
        }
        refresh?.tolerance = seconds / 5
    }

    // MARK: Menu bar item

    private func drawItem() {
        scheduleRefresh()
        guard let button = item.button else { return }
        let ends = Tool.allCases.map { tool in
            model.config.tools.contains(tool) ? model.reset(tool) : nil
        }
        let first = ends.compactMap { $0 }.min()
        let label = !model.config.enabled ? "Off" : first.map { timeLeft($0, from: model.now) } ?? "None"

        let shares = ends.map { ($0?.timeIntervalSince(model.now) ?? 0) / (5 * 3600) }
        let detail = switch model.barStyle {
        case .icon: ""
        case .time: label
        case .bars: "\(shares.map { $0 > 0 ? max(1, Int(($0 * 36).rounded())) : 0 })"
        }
        let look = "\(model.barStyle) \(model.config.enabled) \(model.failed) \(detail)"
        guard look != drawn else { return }
        drawn = look

        button.image = model.barStyle == .bars
            ? Self.bars(shares)
            : NSImage(systemSymbolName: "clock.arrow.circlepath", accessibilityDescription: nil)
        button.imagePosition = .imageLeading
        button.appearsDisabled = !model.config.enabled

        let title = NSMutableAttributedString(string: model.barStyle == .time ? " \(label)" : "", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular),
        ])
        if model.failed {
            title.append(NSAttributedString(string: " \u{25CF}", attributes: [
                .foregroundColor: NSColor.systemRed, .font: NSFont.systemFont(ofSize: 8), .baselineOffset: 2,
            ]))
        }
        button.attributedTitle = title
        button.setAccessibilityLabel(
            (model.barStyle == .icon ? "Usage Ping" : "Usage Ping, next reset \(label)") + (model.failed ? ", a ping failed" : ""))
    }

    /// One bar per tool, as long as the time left in its window.
    private static func bars(_ shares: [Double]) -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 16), flipped: true) { _ in
            for (index, share) in shares.enumerated() {
                let line = NSRect(x: 1, y: 2 + CGFloat(index) * 5, width: 18, height: 2.5)
                NSColor.black.withAlphaComponent(0.3).setFill()
                NSBezierPath(roundedRect: line, xRadius: 1.25, yRadius: 1.25).fill()
                guard share > 0 else { continue }
                var filled = line
                filled.size.width = max(2.5, line.width * min(share, 1))
                NSColor.black.setFill()
                NSBezierPath(roundedRect: filled, xRadius: 1.25, yRadius: 1.25).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    // MARK: Panel

    @objc private func togglePanel() {
        if panel != nil {
            closePanel()
        } else if Date().timeIntervalSince(closedAt) > 0.2 {  // this same click may have just closed it
            openPanel()
        }
    }

    private func openPanel() {
        model.problem = nil
        model.reload()
        model.readLive()

        let host = NSHostingView(rootView: Panel(model: model).onGeometryChange(for: CGSize.self) { $0.size } action: {
            [weak self] size in self?.place(size)
        })
        let size = host.fittingSize
        host.sizingOptions = []
        let glass = NSGlassEffectView()
        glass.cornerRadius = Panel.cornerRadius
        glass.contentView = host
        glass.autoresizingMask = [.width, .height]
        // Focused glass draws a shadow of its own, which the window would cut off
        // square at the corners. Clip it and let the window draw the shadow.
        let background = NSView()
        background.wantsLayer = true
        background.layer?.cornerRadius = Panel.cornerRadius
        background.layer?.cornerCurve = .continuous
        background.layer?.masksToBounds = true
        background.addSubview(glass)

        let panel = KeyPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = background
        panel.delegate = self
        panel.onEscape = { [weak self] in self?.closePanel() }
        self.panel = panel
        scheduleRefresh()
        place(size)
        panel.makeKeyAndOrderFront(nil)
        item.button?.highlight(true)
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.closePanel() }
        }
    }

    /// Keeps the top edge under the menu bar item while the content grows.
    private func place(_ size: CGSize) {
        guard let panel, let button = item.button, let window = button.window, let screen = window.screen else { return }
        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        let x = min(anchor.midX - size.width / 2, screen.visibleFrame.maxX - size.width - 8)
        panel.setFrame(
            NSRect(x: max(x, screen.visibleFrame.minX + 8), y: anchor.minY - 6 - size.height,
                   width: size.width, height: size.height),
            display: true)
        panel.invalidateShadow()
    }

    /// Another app or window took over, for example with Command-Tab.
    func windowDidResignKey(_ notification: Notification) { closePanel() }

    private func closePanel() {
        guard let panel else { return }
        self.panel = nil
        closedAt = Date()
        panel.close()
        scheduleRefresh()
        item.button?.highlight(false)
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
    }
}

final class KeyPanel: NSPanel {
    var onEscape: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEscape() }
}
