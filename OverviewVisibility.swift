import AppKit

/// A stationary desktop window stays put during Show Desktop. Temporarily
/// suppress it in Mission Control without changing the user's visibility choice.
@MainActor
final class OverviewVisibility {
    private weak var panel: NSPanel?
    private var timer: Timer?
    private var manager: NSRunningApplication?
    private var suppressed = false

    init(panel: NSPanel) {
        self.panel = panel
        let timer = Timer(timeInterval:0.2, repeats:true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        timer.tolerance = 0.04
        RunLoop.main.add(timer, forMode:.common)
        self.timer = timer
    }

    deinit { timer?.invalidate() }

    private func update() {
        guard let panel, panel.isVisible || suppressed else { return }
        if manager?.isTerminated != false {
            manager = NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.WindowManager").first
        }
        let hide = manager.map { Self.overviewActive(owner:$0.processIdentifier) } ?? false
        guard hide != suppressed else { return }
        suppressed = hide
        panel.ignoresMouseEvents = hide
        panel.alphaValue = hide ? 0 : 1
    }

    private static func overviewActive(owner:pid_t) -> Bool {
        // macOS 27: WindowManager's Mission Control overlay is immediately
        // below the Dock (19); Show Desktop uses the next layer down (18).
        // Inspect only window levels and process IDs. No screen capture.
        let layer = Int(CGWindowLevelForKey(.dockWindow)) - 1
        guard let items = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],
                                                      kCGNullWindowID) as? [NSDictionary] else { return false }
        return items.contains {
            ($0[kCGWindowLayer] as? Int) == layer && ($0[kCGWindowOwnerPID] as? Int32) == owner
        }
    }
}
