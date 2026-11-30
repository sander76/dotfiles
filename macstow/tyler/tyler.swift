import AppKit
import ApplicationServices
import CoreGraphics

enum TylerError: Error {
    case invalidArguments(String)
    case noActiveWindow
    case noAccessibilityPermission
    case noScreen
    case unableToReadWindow
    case unableToMoveWindow
    case unableToFocusWindow
}

func fail(_ error: TylerError) -> Never {
    let message: String
    switch error {
    case .invalidArguments(let detail):
        message = "Invalid arguments: \(detail)"
        fputs("Usage: tyler --orient L|M|R --cycle [0.2,0.5,1]\n", stderr)
    case .noActiveWindow:
        message = "Could not find the active window."
    case .noAccessibilityPermission:
        message = "Accessibility access is required. Enable Tyler in System Settings > Privacy & Security > Accessibility."
    case .noScreen:
        message = "Could not find a screen."
    case .unableToReadWindow:
        message = "Could not read the active window's position or size."
    case .unableToMoveWindow:
        message = "Could not move or resize the active window."
    case .unableToFocusWindow:
        message = "Could not bring the tiled window to the front."
    }
    fputs("tyler: \(message)\n", stderr)
    exit(1)
}

func parseArguments(_ arguments: [String]) -> (Orientation, [CGFloat]) {
    var orientation: Orientation?
    var cycleValues: [CGFloat] = []
    var index = 1

    while index < arguments.count {
        let argument = arguments[index]

        if argument == "--orient" {
            guard index + 1 < arguments.count else {
                fail(.invalidArguments("missing value for --orient"))
            }
            guard let parsedOrientation = Orientation(arguments[index + 1]) else {
                fail(.invalidArguments("orientation must be L, M, or R"))
            }
            orientation = parsedOrientation
            index += 2
        } else if argument.hasPrefix("--orient=") {
            guard let parsedOrientation = Orientation(String(argument.dropFirst("--orient=".count))) else {
                fail(.invalidArguments("orientation must be L, M, or R"))
            }
            orientation = parsedOrientation
            index += 1
        } else if argument == "--cycle" {
            guard index + 1 < arguments.count else {
                fail(.invalidArguments("missing value for --cycle"))
            }
            cycleValues = parseCycle(arguments[index + 1])
            index += 2
        } else if argument.hasPrefix("--cycle=") {
            cycleValues = parseCycle(String(argument.dropFirst("--cycle=".count)))
            index += 1
        } else if argument == "-h" || argument == "--help" {
            fputs("Usage: tyler --orient L|M|R --cycle [0.2,0.5,1]\n", stdout)
            exit(0)
        } else {
            fail(.invalidArguments("unknown argument '\(argument)'"))
        }
    }

    guard let orientation else {
        fail(.invalidArguments("missing --orient"))
    }
    if cycleValues.isEmpty {
        fail(.invalidArguments("missing --cycle"))
    }
    return (orientation, cycleValues)
}

enum Orientation {
    case left
    case middle
    case right

    init?(_ value: String) {
        switch value.uppercased() {
        case "L": self = .left
        case "M": self = .middle
        case "R": self = .right
        default: return nil
        }
    }
}

func parseCycle(_ rawValue: String) -> [CGFloat] {
    let cleaned = rawValue
        .replacingOccurrences(of: "[", with: "")
        .replacingOccurrences(of: "]", with: "")
        .replacingOccurrences(of: "(", with: "")
        .replacingOccurrences(of: ")", with: "")
    let parts = cleaned.split(separator: ",")
    guard !parts.isEmpty else {
        fail(.invalidArguments("cycle must contain at least one ratio"))
    }

    var values = parts.compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
    guard values.count == parts.count else {
        fail(.invalidArguments("cycle contains a non-number"))
    }
    guard values.allSatisfy({ $0 > 0 && $0 <= 1 }) else {
        fail(.invalidArguments("cycle ratios must be greater than 0 and at most 1"))
    }

    values = Array(Set(values)).sorted()
    return values.map { CGFloat($0) }
}

func attributeValue<T>(_ element: AXUIElement, _ attribute: String) -> T? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
        return nil
    }
    return value as? T
}

func pointAttribute(_ element: AXUIElement, _ attribute: String) -> CGPoint? {
    guard let value: AXValue = attributeValue(element, attribute) else {
        return nil
    }
    var point = CGPoint.zero
    guard AXValueGetValue(value, .cgPoint, &point) else {
        return nil
    }
    return point
}

func sizeAttribute(_ element: AXUIElement, _ attribute: String) -> CGSize? {
    guard let value: AXValue = attributeValue(element, attribute) else {
        return nil
    }
    var size = CGSize.zero
    guard AXValueGetValue(value, .cgSize, &size) else {
        return nil
    }
    return size
}

func booleanAttribute(_ element: AXUIElement, _ attribute: String) -> Bool? {
    guard let value: NSNumber = attributeValue(element, attribute) else {
        return nil
    }
    return value.boolValue
}

func findTargetWindow(pid: pid_t) -> AXUIElement? {
    let application = AXUIElementCreateApplication(pid)
    guard let windows: [AXUIElement] = attributeValue(application, kAXWindowsAttribute as String) else {
        return nil
    }

    if let focused = windows.first(where: { booleanAttribute($0, kAXFocusedAttribute as String) == true }) {
        return focused
    }
    if let main = windows.first(where: { booleanAttribute($0, kAXMainAttribute as String) == true }) {
        return main
    }
    return windows.first { window in
        let subrole: String? = attributeValue(window, kAXSubroleAttribute as String)
        let minimized = booleanAttribute(window, kAXMinimizedAttribute as String) == true
        return (subrole == nil || subrole == kAXStandardWindowSubrole as String) && !minimized
    }
}

func currentTargetPID() -> pid_t? {
    guard let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else {
        return nil
    }

    for window in windows where (window[kCGWindowLayer as String] as? Int) == 0 {
        guard let pidNumber = window[kCGWindowOwnerPID as String] as? NSNumber else {
            continue
        }
        let pid = pidNumber.int32Value
        if pid != ProcessInfo.processInfo.processIdentifier,
           NSRunningApplication(processIdentifier: pid) != nil {
            return pid
        }
    }
    return nil
}

func screenForWindow(position: CGPoint, size: CGSize) -> NSScreen {
    let windowCenter = NSPoint(
        x: position.x + size.width / 2,
        y: position.y + size.height / 2
    )

    if let screen = NSScreen.screens.first(where: { screen in
        let primaryHeight = NSScreen.screens.first?.frame.maxY ?? screen.frame.maxY
        let visible = screen.visibleFrame
        let axY = primaryHeight - visible.maxY
        let axRect = CGRect(
            x: visible.minX,
            y: axY,
            width: visible.width,
            height: visible.height
        )
        return axRect.contains(windowCenter)
    }) {
        return screen
    }
    return NSScreen.main ?? NSScreen.screens.first!
}

func nextCycleRatio(currentRatio: CGFloat, cycle: [CGFloat]) -> CGFloat {
    let rounded = (currentRatio * 1000).rounded() / 1000

    if let exactIndex = cycle.firstIndex(where: { abs($0 - rounded) < 0.0005 }) {
        if exactIndex + 1 < cycle.count {
            return cycle[exactIndex + 1]
        }
        return cycle[0]
    }

    if let next = cycle.first(where: { $0 > rounded }) {
        return next
    }
    return cycle[0]
}

guard AXIsProcessTrusted() else {
    fail(.noAccessibilityPermission)
}

let parsed = parseArguments(CommandLine.arguments)
let orientation = parsed.0
let cycle = parsed.1

guard let targetPID = currentTargetPID() else {
    fail(.noActiveWindow)
}

guard let targetWindow = findTargetWindow(pid: targetPID) else {
    fail(.noActiveWindow)
}
guard let position = pointAttribute(targetWindow, kAXPositionAttribute as String),
      let size = sizeAttribute(targetWindow, kAXSizeAttribute as String) else {
    fail(.unableToReadWindow)
}
guard !NSScreen.screens.isEmpty else {
    fail(.noScreen)
}

let targetScreen = screenForWindow(position: position, size: size)
let primaryMaxY = NSScreen.screens.first?.frame.maxY ?? targetScreen.frame.maxY
let visibleFrame = targetScreen.visibleFrame
let windowY = primaryMaxY - visibleFrame.maxY
let newRatio = nextCycleRatio(currentRatio: size.width / visibleFrame.width, cycle: cycle)
let newWidth = visibleFrame.width * newRatio

let newX: CGFloat
switch orientation {
case .left:
    newX = visibleFrame.minX
case .middle:
    newX = visibleFrame.midX - newWidth / 2
case .right:
    newX = visibleFrame.maxX - newWidth
}

var newPosition = CGPoint(x: newX, y: windowY)
var newSize = CGSize(width: newWidth, height: visibleFrame.height)
guard let positionValue = AXValueCreate(.cgPoint, &newPosition),
      let sizeValue = AXValueCreate(.cgSize, &newSize),
      AXUIElementSetAttributeValue(targetWindow, kAXPositionAttribute as CFString, positionValue) == .success,
      AXUIElementSetAttributeValue(targetWindow, kAXSizeAttribute as CFString, sizeValue) == .success else {
    fail(.unableToMoveWindow)
}

guard NSRunningApplication(processIdentifier: targetPID)?.activate() == true,
      AXUIElementPerformAction(targetWindow, kAXRaiseAction as CFString) == .success else {
    fail(.unableToFocusWindow)
}
