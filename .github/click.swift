import CoreGraphics
import Foundation
// click <x> <y>, in points, or as a share of the screen when below 1. Prints where it clicked.
var p = CGPoint(x: Double(CommandLine.arguments[1])!, y: Double(CommandLine.arguments[2])!)
let screen = CGDisplayBounds(CGMainDisplayID())
if p.x < 1 { p = CGPoint(x: p.x * screen.width, y: p.y * screen.height) }
for (kind, pause) in [(CGEventType.mouseMoved, 0.15), (.leftMouseDown, 0.08), (.leftMouseUp, 0.05)] {
    CGEvent(mouseEventSource: nil, mouseType: kind, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: pause)
}
print(p.x, p.y)
