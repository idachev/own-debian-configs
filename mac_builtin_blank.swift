// mac_builtin_blank - keep the built-in display black while an external
// display is connected, and show it while the mouse pointer is on it.
//
// macOS has no per-display sleep (`pmset displaysleepnow` turns off every
// display), so this covers the built-in display with a black window. The
// window ignores clicks and goes away when the program exits, also on a crash.
//
// Usage: mac_builtin_blank [SECONDS]. SECONDS is how long the display stays
// visible after the pointer leaves it (default 5).
// Start and stop it with mac_builtin_blank.sh.

import AppKit

let pollSeconds = 0.1
let blankDelay: TimeInterval

switch CommandLine.arguments.count {
case 1:
    blankDelay = 5
case 2:
    guard let value = Double(CommandLine.arguments[1]), value.isFinite, value >= 0 else {
        fputs("mac_builtin_blank: SECONDS must be a number >= 0\n", stderr)
        exit(2)
    }
    blankDelay = value
default:
    fputs("Usage: mac_builtin_blank [SECONDS]\n", stderr)
    exit(2)
}

func displayID(_ screen: NSScreen) -> CGDirectDisplayID? {
    let key = NSDeviceDescriptionKey("NSScreenNumber")
    return (screen.deviceDescription[key] as? NSNumber)?.uint32Value
}

func isBuiltin(_ screen: NSScreen) -> Bool {
    guard let id = displayID(screen) else { return false }
    return CGDisplayIsBuiltin(id) != 0
}

func isMirrored(_ screen: NSScreen) -> Bool {
    guard let id = displayID(screen) else { return false }
    return CGDisplayIsInMirrorSet(id) != 0
}

func makeCover() -> NSWindow {
    let window = NSWindow(contentRect: .zero, styleMask: .borderless,
                          backing: .buffered, defer: false)
    window.backgroundColor = .black
    window.isOpaque = true
    window.hasShadow = false
    window.ignoresMouseEvents = true
    window.isReleasedWhenClosed = false
    window.animationBehavior = .none
    // Above the menu bar and the Dock, on every Space and full-screen app.
    window.level = .screenSaver
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary,
                                 .stationary, .ignoresCycle]
    return window
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let cover = makeCover()
// The first blank comes at once if the pointer is on another display.
var lastOnBuiltin = -Double.infinity

func showCover(on screen: NSScreen) {
    if cover.frame != screen.frame {
        cover.setFrame(screen.frame, display: true)
    }
    if !cover.isVisible {
        cover.orderFrontRegardless()
    }
}

func update() {
    let screens = NSScreen.screens
    // A mirrored built-in display shows on an external one too: never cover it.
    guard let builtin = screens.first(where: isBuiltin), !isMirrored(builtin),
          screens.contains(where: { !isBuiltin($0) }) else {
        cover.orderOut(nil)
        return
    }

    let now = ProcessInfo.processInfo.systemUptime
    if NSMouseInRect(NSEvent.mouseLocation, builtin.frame, false) {
        lastOnBuiltin = now
        cover.orderOut(nil)
    } else if now - lastOnBuiltin >= blankDelay {
        showCover(on: builtin)
    }
}

// App Nap would slow the timer down while the cover is hidden.
let activity = ProcessInfo.processInfo.beginActivity(
    options: .userInitiatedAllowingIdleSystemSleep,
    reason: "Follow the mouse pointer")
let timer = Timer(timeInterval: pollSeconds, repeats: true) { _ in update() }
timer.tolerance = pollSeconds / 2
RunLoop.main.add(timer, forMode: .common)
app.run()
