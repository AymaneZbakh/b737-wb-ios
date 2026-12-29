import SwiftUI
import UIKit

/// A number on iPad, typed on Apple's small number pad. Closing that pad leaves its field active, and iPadOS then opens the full
/// keyboard for it at the next touch. So the field is let go as soon as the app is touched, and every opening is a first one.
struct PadNumber: UIViewRepresentable {
    static var font: UIFont { UIFontMetrics(forTextStyle: .title3).scaledFont(for: .monospacedDigitSystemFont(ofSize: 20, weight: .semibold)) }

    @Binding var text: String
    @Binding var editing: Bool
    let decimal: Bool
    /// Goes up by one each time the row is tapped.
    let opened: Int
    let title: String
    let caption: String

    func makeUIView(context: Context) -> Box { Box(self) }
    func updateUIView(_ box: Box, context: Context) { box.update(self) }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Box, context: Context) -> CGSize? {
        CGSize(width: proposal.replacingUnspecifiedDimensions().width, height: Self.font.lineHeight.rounded(.up))
    }

    final class Box: UIView, UITextFieldDelegate {
        private var number: PadNumber
        private var field = Entry()
        private var began = Date.distantPast

        init(_ number: PadNumber) {
            self.number = number
            super.init(frame: .zero)
            place(field)
            if Probe.way == 7 { NotificationCenter.default.addObserver(self, selector: #selector(rising), name: UIResponder.keyboardWillShowNotification, object: nil) }
        }

        required init?(coder: NSCoder) { fatalError("made in code only") }

        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? { nil }

        func update(_ new: PadNumber) {
            let open = new.opened != number.opened
            number = new
            field.accessibilityHint = new.caption
            if !field.isFirstResponder, field.text != new.text { field.text = new.text }
            // After SwiftUI has finished drawing, since opening the field changes the row again.
            if open { DispatchQueue.main.async { self.open() } }
        }

        private func place(_ field: UITextField) {
            field.clipsToBounds = false
            if Probe.way == 5 {
                field.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 1)
                field.autoresizingMask = [.flexibleWidth]
            } else {
                field.frame = bounds
                field.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            }
            field.keyboardType = number.decimal ? .decimalPad : .numberPad
            field.text = number.text
            field.placeholder = "0"
            field.font = PadNumber.font
            field.adjustsFontForContentSizeCategory = true
            field.textColor = .label
            field.textAlignment = .right
            field.tintColor = UIColor(Color.brandText)
            field.accessibilityLabel = number.title
            field.accessibilityHint = number.caption
            field.delegate = self
            field.addTarget(self, action: #selector(typed), for: .editingChanged)
            addSubview(field)
        }

        private func open() {
            Probe.log("open, way \(Probe.way)")
            field.resignFirstResponder()
            field.becomeFirstResponder()
            // The first key replaces the old number.
            field.selectAll(nil)
        }

        @objc private func rising(_ note: Notification) {
            guard field.isFirstResponder, Date().timeIntervalSince(began) > 0.5,
                  let from = note.userInfo?[UIResponder.keyboardFrameBeginUserInfoKey] as? CGRect, let to = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
                  let height = window?.screen.bounds.height else { return }
            Probe.log("rising from \(from) to \(to)")
            if from.minY >= height, to.minY < height { field.resignFirstResponder() }
        }

        @objc private func typed() { Probe.log("typed, now \(field.text ?? "")"); number.text = field.text ?? "" }

        func textFieldDidBeginEditing(_ field: UITextField) {
            number.editing = true
            began = Date()
            LetGo.field = field
            if let window, window.gestureRecognizers?.contains(where: { $0 is LetGo }) != true { window.addGestureRecognizer(LetGo()) }
        }
        func textFieldDidEndEditing(_ field: UITextField) { number.editing = false }
        func textFieldShouldReturn(_ field: UITextField) -> Bool { field.resignFirstResponder() }
        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange, replacementString new: String) -> Bool { isNumber(new) }
    }

    /// Ends the open number when a finger lands on the app, before iPadOS reacts to that touch. The touch itself goes on as usual.
    final class LetGo: UIGestureRecognizer {
        static weak var field: UITextField?

        init() {
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
            delaysTouchesEnded = false
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            Probe.log("let go \(Self.field != nil)")
            Self.field?.resignFirstResponder()
            Self.field = nil
            state = .failed
        }
    }
}

final class Entry: UITextField {
    private var full: CGFloat { superview?.bounds.height ?? bounds.height }
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        if Probe.way == 4 { Probe.log("asked whether \(Int(point.x)),\(Int(point.y)) is inside"); return false }
        return super.point(inside: point, with: event)
    }
    override func textRect(forBounds bounds: CGRect) -> CGRect { Probe.way == 5 ? CGRect(x: 0, y: 0, width: bounds.width, height: full) : super.textRect(forBounds: bounds) }
    override func editingRect(forBounds bounds: CGRect) -> CGRect { Probe.way == 5 ? CGRect(x: 0, y: 0, width: bounds.width, height: full) : super.editingRect(forBounds: bounds) }
}
