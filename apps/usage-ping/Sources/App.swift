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
        let timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.reload() }
        }
        timer.tolerance = 10
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.reload() }
        }
    }

    // MARK: Menu bar item

    private func drawItem() {
        guard let button = item.button else { return }
        let ends = Tool.allCases.map { tool in
            model.config.tools.contains(tool) ? model.reset(tool) : nil
        }
        let first = ends.compactMap { $0 }.min()
        let label = !model.config.enabled ? "Off" : first.map { timeLeft($0, from: model.now) } ?? "None"

        button.image = model.barStyle == .bars
            ? Self.bars(ends.map { ($0?.timeIntervalSince(model.now) ?? 0) / (5 * 3600) })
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
            "Usage Ping, next reset \(label)" + (model.failed ? ", a ping failed" : ""))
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
        if panel == nil { openPanel() } else { closePanel() }
    }

    private func openPanel() {
        model.problem = nil
        model.reload()
        model.readLive()

        let host = NSHostingView(rootView: Panel(model: model).onGeometryChange(for: CGSize.self) { $0.size } action: {
            [weak self] size in self?.place(size)
        })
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
        panel.onEscape = { [weak self] in self?.closePanel() }
        self.panel = panel
        place(NSHostingView(rootView: Panel(model: model)).fittingSize)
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

    private func closePanel() {
        panel?.close()
        panel = nil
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
