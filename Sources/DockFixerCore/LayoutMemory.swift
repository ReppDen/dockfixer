import CoreGraphics
import Foundation

/// Where every window stood the last time each set of displays was in use,
/// so that a set coming back gets its windows back where they were.
///
/// Unplugging a display makes macOS herd every window onto the displays that
/// are left and shrink it to fit; plugging it back in returns some of them,
/// still at the small size, and leaves the rest. What the windows looked like
/// before has to be known by then, and reading it when the change is first
/// announced is too late: macOS starts moving windows before the first
/// notification reaches the app, and a reading taken 2ms after it held
/// windows already pushed halfway onto the laptop. Putting those back took
/// windows off a monitor macOS had just filled correctly.
///
/// So windows are read while nothing is changing — a second after the last
/// window moved, resized, opened or was minimised — and a change of layout
/// throws away a reading still waiting, because the moves that started it
/// may be macOS's own. `Recorder` decides when.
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

    /// Whether the window server's displays are the ones `screens` describe.
    /// `NSScreen` catches up with a change only when the main thread gets to
    /// the notification, while window bounds are already in the new
    /// arrangement; a reading taken in between would be filed under the
    /// layout that has just gone.
    /// Compared as sets of frames, not counted: mirrored displays are two
    /// active displays with one frame and one `NSScreen`.
    public static func displaysMatch(_ screens: [ScreenInfo], displayBounds: [CGRect]) -> Bool {
        screens.allSatisfy { screen in displayBounds.contains { $0 == screen.axFrame } }
            && displayBounds.allSatisfy { bounds in screens.contains { $0.axFrame == bounds } }
    }

    /// When to read the windows. Events in, one action out; the app keeps
    /// the timer and does the reading.
    public struct Recorder: Sendable {
        /// How long windows have to stay still before they are read. A drag
        /// announces a move some sixty times a second; a reading costs about
        /// 2ms, so one per drag rather than one per move.
        public static let quiet: TimeInterval = 1

        public enum Event: Equatable, Sendable {
            /// A window moved, resized, opened, or was minimised or restored.
            case windowsChanged
            /// The first notification of a Dock or display change.
            case layoutChanging
            /// The change is over, whether or not anything came of it.
            case layoutSettled
            /// `quiet` has passed since the timer was last started.
            case quiet
        }

        public enum Action: Equatable, Sendable {
            /// Start the timer, or start it again if it is running.
            case wait
            case stopWaiting
            case read
            case nothing
        }

        private var layoutChanging = false

        public init() {}

        public mutating func handle(_ event: Event) -> Action {
            switch event {
            case .windowsChanged:
                // While the layout changes, moves are macOS's; the end of the
                // change starts the wait instead.
                return layoutChanging ? .nothing : .wait
            case .layoutChanging:
                layoutChanging = true
                return .stopWaiting
            case .layoutSettled:
                layoutChanging = false
                return .wait
            case .quiet:
                return layoutChanging ? .nothing : .read
            }
        }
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
    /// space as window bounds.
    public static func activeDisplayBounds() -> [CGRect] {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count)).map { CGDisplayBounds($0) }
    }
}
