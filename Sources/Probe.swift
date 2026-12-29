import GameController
import SwiftUI
import UIKit

/// Experiment only: writes down everything that makes iPadOS load a keyboard, with the time and who asked.
enum Probe {
    static let off = UserDefaults.standard.integer(forKey: "off")
    static let old = UserDefaults.standard.integer(forKey: "old") > 0
    static let way = max(1, UserDefaults.standard.integer(forKey: "way"))
    static let scene = UserDefaults.standard.string(forKey: "scene") ?? ""
    static let auto = UserDefaults.standard.integer(forKey: "auto")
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
        log("==== launch, \(UIDevice.current.systemVersion) old=\(old) way=\(way) scene=\(scene) auto=\(auto)")
        swap(UIResponder.self, #selector(UIResponder.reloadInputViews), #selector(UIResponder.probe_reload))
        swap(UITextField.self, #selector(UITextField.becomeFirstResponder), #selector(UITextField.probe_become))
        swap(UITextField.self, #selector(UITextField.resignFirstResponder), #selector(UITextField.probe_resign))
        swap(UIApplication.self, #selector(UIApplication.sendEvent(_:)), #selector(UIApplication.probe_send(_:)))
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { log("fields " + places().joined(separator: ";")) }
        let names: [NSNotification.Name] = [UIResponder.keyboardWillShowNotification, UIResponder.keyboardDidShowNotification, UIResponder.keyboardWillHideNotification,
            UIResponder.keyboardDidHideNotification, UIResponder.keyboardWillChangeFrameNotification, UITextField.textDidBeginEditingNotification, UITextField.textDidEndEditingNotification]
        for name in names {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { note in
                let end = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect).map { "\($0)" } ?? ""
                let type = (note.object as? UITextField).map { "keyboardType \($0.keyboardType.rawValue) popover \(popover($0)) hardware \(GCKeyboard.coalesced != nil)" } ?? ""
                log("note \(name.rawValue) \(end)\(type)")
            }
        }
        // Focus without any touch, as code would do it.
        if auto > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 6) { log("focus by code"); _ = field(in: nil)?.becomeFirstResponder() } }
        link = CADisplayLink(target: watcher, selector: #selector(Watcher.look))
        link?.add(to: .main, forMode: .common)
    }

    private static func popover(_ field: UITextField) -> String {
        if #available(iOS 26.1, *) { return "\(field.allowsNumberPadPopover)" }
        return "unknown"
    }

    private static func places() -> [String] {
        var found: [CGRect] = []
        func walk(_ view: UIView) {
            if view is UITextField { found.append(view.convert(view.bounds, to: nil)) }
            view.subviews.forEach(walk)
        }
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).forEach(walk)
        return found.sorted { $0.midY < $1.midY }.map { "\(Int($0.midX)),\(Int($0.midY))" }
    }

    private static func field(in view: UIView?) -> UITextField? {
        guard let view else {
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            return windows.lazy.compactMap { field(in: $0) }.first
        }
        if let found = view as? UITextField { return found }
        return view.subviews.lazy.compactMap { field(in: $0) }.first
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

extension UIApplication {
    @objc func probe_send(_ event: UIEvent) {
        for touch in event.allTouches ?? [] where touch.phase == .began {
            let p = touch.location(in: nil)
            Probe.log("touch \(Int(p.x)),\(Int(p.y)) in \(touch.window.map { NSStringFromClass(type(of: $0)) } ?? "none")")
        }
        probe_send(event)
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

/// Fields with nothing of the app around them, for comparison.
struct PlainPage: View {
    @State private var text = "15000"
    var body: some View {
        VStack(spacing: 40) {
            Text("Blank").padding(.top, 60)
            Group { if Probe.scene == "swiftui" { TextField("0", text: $text).keyboardType(.numberPad) } else { PlainField() } }
                .frame(width: 200, height: 44).border(.gray)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

struct PlainField: UIViewRepresentable {
    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.keyboardType = .numberPad
        field.text = "15000"
        if #available(iOS 26.1, *), Probe.scene == "uikitTrue" { field.allowsNumberPadPopover = true }
        return field
    }
    func updateUIView(_ field: UITextField, context: Context) {}
}
