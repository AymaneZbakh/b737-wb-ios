import CoreGraphics
import Foundation
let p = CGPoint(x: Double(CommandLine.arguments[1])!, y: Double(CommandLine.arguments[2])!)
for (kind, pause) in [(CGEventType.mouseMoved, 0.15), (.leftMouseDown, 0.08), (.leftMouseUp, 0.05)] {
    CGEvent(mouseEventSource: nil, mouseType: kind, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: pause)
}
