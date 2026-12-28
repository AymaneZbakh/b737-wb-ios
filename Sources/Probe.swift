import SwiftUI
import UIKit

/// Experiment only: writes down everything that makes iPadOS load a keyboard, with the time and who asked.
enum Probe {
    static let off = UserDefaults.standard.integer(forKey: "off")
    private static let file = URL.documentsDirectory.appending(path: "probe.txt")
    private static var link: CADisplayLink?
    private static let watcher = Watcher()

    static func log(_ words: String) {
        let line = String(format: "%.3f off=%d ", Date().timeIntervalSince1970, off) + words + "\n"
        if let handle = try? FileHandle(forWritingTo: file) { handle.seekToEndOfFile(); handle.write(Data(line.utf8)); try? handle.close() }
        else { try? line.write(to: file, atomically: true, encoding: .utf8) }
    }

    static func stack(_ words: String) {
        let calls = Thread.callStackSymbols.dropFirst(2).prefix(26).map { line -> String in
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            return parts.count > 3 ? parts[1] + ":" + parts[3...].joined(separator: " ").prefix(90) : line
        }
        log(words + "\n      " + calls.joined(separator: "\n      "))
    }

    static func swap(_ type: AnyClass, _ old: Selector, _ new: Selector) {
        guard let a = class_getInstanceMethod(type, old), let b = class_getInstanceMethod(type, new) else { return log("no \(old)") }
        method_exchangeImplementations(a, b)
    }

    static func start() {
        log("==== launch, \(UIDevice.current.systemVersion)")
        swap(UIResponder.self, #selector(UIResponder.reloadInputViews), #selector(UIResponder.probe_reload))
        swap(UITextField.self, #selector(UITextField.becomeFirstResponder), #selector(UITextField.probe_become))
        swap(UITextField.self, #selector(UITextField.resignFirstResponder), #selector(UITextField.probe_resign))
        let names: [NSNotification.Name] = [UIResponder.keyboardWillShowNotification, UIResponder.keyboardDidShowNotification, UIResponder.keyboardWillHideNotification,
            UIResponder.keyboardDidHideNotification, UIResponder.keyboardWillChangeFrameNotification, UITextField.textDidBeginEditingNotification, UITextField.textDidEndEditingNotification]
        for name in names {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { note in
                let end = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect).map { "\($0)" } ?? ""
                let type = (note.object as? UITextField).map { "keyboardType \($0.keyboardType.rawValue)" } ?? ""
                log("note \(name.rawValue) \(end)\(type)")
            }
        }
        link = CADisplayLink(target: watcher, selector: #selector(Watcher.look))
        link?.add(to: .main, forMode: .common)
    }

    /// Looks at the keyboard's own windows every frame and notes each change.
    final class Watcher: NSObject {
        private var last = ""
        @objc func look() {
            let pick = NSSelectorFromString("allWindowsIncludingInternalWindows:onlyVisibleWindows:")
            guard let method = class_getClassMethod(UIWindow.self, pick) else { return }
            typealias All = @convention(c) (AnyClass, Selector, Bool, Bool) -> NSArray
            let windows = unsafeBitCast(method_getImplementation(method), to: All.self)(UIWindow.self, pick, true, true)
            var seen: [String] = []
            func walk(_ view: UIView, _ depth: Int) {
                let name = NSStringFromClass(type(of: view))
                if ["InputSetHost", "Popover", "Keyboard", "Keypad", "NumberPad"].contains(where: name.contains), !view.isHidden, view.alpha > 0.01 {
                    let f = view.convert(view.bounds, to: nil)
                    seen.append("\(name)(\(Int(f.minX)),\(Int(f.minY)),\(Int(f.width))x\(Int(f.height)))")
                }
                if depth < 9 { view.subviews.forEach { walk($0, depth + 1) } }
            }
            for case let window as UIWindow in windows where NSStringFromClass(type(of: window)) != "UIWindow" { walk(window, 0) }
            let now = seen.joined(separator: " ")
            if now != last { last = now; Probe.log("views " + (now.isEmpty ? "none" : String(now.prefix(900)))) }
        }
    }
}

extension UIResponder {
    @objc func probe_reload() { Probe.stack("reloadInputViews on \(type(of: self))"); probe_reload() }
}

extension UITextField {
    @objc func probe_become() -> Bool {
        Probe.stack("becomeFirstResponder, already \(isFirstResponder)")
        let done = probe_become()
        Probe.log("became \(done)")
        return done
    }
    @objc func probe_resign() -> Bool { Probe.stack("resignFirstResponder"); return probe_resign() }
}

struct RowTap: ViewModifier {
    let action: () -> Void
    func body(content: Content) -> some View {
        if Probe.off & 1 == 0 { content.onTapGesture(perform: action) } else { content }
    }
}
