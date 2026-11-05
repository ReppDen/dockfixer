import CoreGraphics

/// Where every window stood the last time each set of displays was in use,
/// so that a set coming back gets its windows back where they were.
///
/// Unplugging a display makes macOS herd every window onto the displays that
/// are left and shrink it to fit; plugging it back in returns some of them,
/// still at the small size, and leaves the rest. What the windows looked like
/// before is gone by then, so it is read at the first sign of a change — the
/// first notification of a burst, before the layout has settled — and kept
/// under the layout that was in use until that moment.
///
/// Windows are told apart by the window server's number, which a window keeps
/// for as long as it is open. A window closed and opened again is a new window
/// and is not put back; neither is anything after DockFixer itself restarts,
/// because this lives only in memory.
public struct LayoutMemory: Sendable {

    private var layouts: [String: [CGWindowID: CGRect]] = [:]

    public init() {}

    /// The name a set of displays is remembered under: which displays, and
    /// where each one sits and how large it is. The visible frames are left
    /// out, so the Dock changing size or edge is the same layout still, and
    /// only refreshes what is kept for it.
    public static func key(_ screens: [ScreenInfo]) -> String {
        screens
            .sorted { $0.displayID < $1.displayID }
            .map { "\($0.displayID):\($0.axFrame.logDescription)" }
            .joined(separator: "|")
    }

    /// Replaces whatever was kept for this layout: windows closed since are
    /// dropped with the old reading rather than piling up.
    public mutating func remember(_ frames: [CGWindowID: CGRect], for screens: [ScreenInfo]) {
        layouts[Self.key(screens)] = frames
    }

    public func frames(for screens: [ScreenInfo]) -> [CGWindowID: CGRect]? {
        layouts[Self.key(screens)]
    }

    /// The windows to put back and where: the ones remembered for this
    /// layout that are not already there, give or take `tolerance` — some
    /// applications round a frame to their own grid.
    public static func targets(saved: [CGWindowID: CGRect],
                               current: [(id: CGWindowID, frame: CGRect)],
                               tolerance: CGFloat = 2) -> [CGWindowID: CGRect] {
        var targets: [CGWindowID: CGRect] = [:]
        for window in current {
            guard let target = saved[window.id],
                  !window.frame.isClose(to: target, tolerance: tolerance)
            else { continue }
            targets[window.id] = target
        }
        return targets
    }

    /// How many of `frames` touch none of `displays`. Read at the start of a
    /// change, it says whether the reading came in time: after an unplug,
    /// windows still on the display that has gone mean macOS had not moved
    /// them yet.
    public static func onNoDisplay(_ frames: [CGWindowID: CGRect], displays: [CGRect]) -> Int {
        frames.values.filter { frame in !displays.contains { $0.intersects(frame) } }.count
    }

    /// Every ordinary window the window server knows of, on any Space, by its
    /// number. Bounds and numbers are given without Screen Recording access,
    /// and the call takes milliseconds, which matters here: reading the same
    /// through Accessibility asks every application in turn, and macOS is
    /// moving the windows while it does.
    public static func windowFrames() -> [CGWindowID: CGRect] {
        guard let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements],
                                                    kCGNullWindowID) as? [[String: Any]]
        else { return [:] }
        var frames: [CGWindowID: CGRect] = [:]
        for entry in list {
            guard entry[kCGWindowLayer as String] as? Int == 0,
                  let id = entry[kCGWindowNumber as String] as? CGWindowID,
                  let bounds = entry[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = bounds["X"], let y = bounds["Y"],
                  let w = bounds["Width"], let h = bounds["Height"],
                  w > 1, h > 1
            else { continue }
            frames[id] = CGRect(x: x, y: y, width: w, height: h)
        }
        return frames
    }

    /// The displays as the window server has them this moment, in the same
    /// space as window bounds. `NSScreen` catches up only when the main
    /// thread gets to the notification, which is too late to tell whether
    /// windows were still on a display that has just gone.
    public static func activeDisplayBounds() -> [CGRect] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count)).map { CGDisplayBounds($0) }
    }
}
