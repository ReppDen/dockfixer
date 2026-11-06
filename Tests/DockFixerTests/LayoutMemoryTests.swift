import CoreGraphics
import DockFixerCore

// A laptop on its own, and the same laptop with a monitor above it.
private let laptopFrame = CGRect(x: 0, y: 0, width: 1512, height: 982)

private func laptop(dock: CGFloat = 52, at origin: CGPoint = .zero) -> ScreenInfo {
    let frame = CGRect(origin: origin, size: laptopFrame.size)
    return ScreenInfo(displayID: 1, axFrame: frame,
                      axVisibleFrame: CGRect(x: frame.minX + dock, y: frame.minY + 33,
                                             width: frame.width - dock, height: frame.height - 33),
                      isPrimary: origin == .zero, localizedName: "Built-in")
}

private func monitor(width: CGFloat = 2560) -> ScreenInfo {
    let frame = CGRect(x: 0, y: -1440, width: width, height: 1440)
    return ScreenInfo(displayID: 7, axFrame: frame, axVisibleFrame: frame,
                      isPrimary: false, localizedName: "DELL")
}

/// Which set of displays windows are remembered under.
func layoutMemoryKey(_ t: TestRun) {
    t.expect(LayoutMemory.key([laptop(dock: 52)]) == LayoutMemory.key([laptop(dock: 60)]),
             "the Dock changing size is the same layout")
    t.expect(LayoutMemory.key([laptop(), monitor()]) == LayoutMemory.key([monitor(), laptop()]),
             "the order displays are listed in does not matter")
    t.expect(LayoutMemory.key([laptop()]) != LayoutMemory.key([laptop(), monitor()]),
             "a monitor plugged in is another layout")
    t.expect(LayoutMemory.key([laptop(), monitor()]) != LayoutMemory.key([laptop(), monitor(width: 1920)]),
             "the monitor at another resolution is another layout")
    t.expect(LayoutMemory.key([laptop(), monitor()])
                != LayoutMemory.key([laptop(at: CGPoint(x: 400, y: 0)), monitor()]),
             "the displays arranged differently are another layout")
}

/// Each layout keeps the last reading of its own.
func layoutMemoryRemember(_ t: TestRun) {
    var memory = LayoutMemory()
    let alone = [laptop()]
    let docked = [laptop(), monitor()]
    t.expect(memory.frames(for: docked) == nil, "nothing is known before anything is remembered")

    memory.remember([1: CGRect(x: 100, y: -1200, width: 1800, height: 1100)], for: docked)
    memory.remember([1: CGRect(x: 52, y: 33, width: 1460, height: 949)], for: alone)
    t.expect(memory.frames(for: docked)?[1] == CGRect(x: 100, y: -1200, width: 1800, height: 1100),
             "the monitor's layout keeps the window's frame on the monitor")
    t.expect(memory.frames(for: [laptop(dock: 70)])?[1] == CGRect(x: 52, y: 33, width: 1460, height: 949),
             "the laptop's layout is found whatever the Dock does")

    memory.remember([2: CGRect(x: 0, y: -1440, width: 800, height: 600)], for: docked)
    t.expect(memory.frames(for: docked)?[1] == nil, "a new reading replaces the old one, closed windows and all")
}

/// Which windows are put back, and where.
func layoutMemoryTargets(_ t: TestRun) {
    let saved: [CGWindowID: CGRect] = [
        1: CGRect(x: 100, y: -1200, width: 1800, height: 1100),
        2: CGRect(x: 60, y: 40, width: 700, height: 500),
    ]
    let targets = LayoutMemory.targets(saved: saved, current: [
        (1, CGRect(x: 52, y: 33, width: 1460, height: 949)),
        (2, CGRect(x: 61, y: 41, width: 699, height: 501)),
        (3, CGRect(x: 0, y: 0, width: 300, height: 300)),
    ])
    t.expect(targets[1] == saved[1], "a window macOS moved goes back")
    t.expect(targets[2] == nil, "a window within 2pt of its place is left alone")
    t.expect(targets[3] == nil, "a window not remembered is left alone")
}

/// Whether the window server already has another set of displays.
func layoutMemoryDisplaysMatch(_ t: TestRun) {
    let docked = [laptop(), monitor()]
    t.expect(LayoutMemory.displaysMatch(docked, displayBounds: [monitor().axFrame, laptopFrame]),
             "the same displays in another order match")
    t.expect(!LayoutMemory.displaysMatch(docked, displayBounds: [laptopFrame]),
             "a monitor the window server has already let go does not")
    t.expect(!LayoutMemory.displaysMatch([laptop()], displayBounds: [laptopFrame, monitor().axFrame]),
             "a monitor NSScreen has not caught up with does not")
    t.expect(LayoutMemory.displaysMatch([laptop()], displayBounds: [laptopFrame, laptopFrame]),
             "a mirrored display is the one it mirrors")
}

/// When the windows are read.
func layoutMemoryRecorder(_ t: TestRun) {
    var recorder = LayoutMemory.Recorder()
    t.expect(recorder.handle(.windowsChanged) == .wait, "a window moving starts the wait")
    t.expect(recorder.handle(.windowsChanged) == .wait, "another move starts it again")
    t.expect(recorder.handle(.quiet) == .read, "windows still for long enough are read")

    // An unplug: macOS moves windows just before the first notification.
    t.expect(recorder.handle(.windowsChanged) == .wait, "macOS's first moves look like the user's")
    t.expect(recorder.handle(.layoutChanging) == .stopWaiting, "the change throws that wait away")
    t.expect(recorder.handle(.windowsChanged) == .nothing, "moves during the change start nothing")
    t.expect(recorder.handle(.quiet) == .nothing, "a wait that fires during the change reads nothing")
    t.expect(recorder.handle(.layoutSettled) == .wait, "the end of the change starts the wait")
    t.expect(recorder.handle(.quiet) == .read, "and the new layout is read once still")
}
