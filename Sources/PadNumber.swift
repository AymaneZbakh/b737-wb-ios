import SwiftUI
import UIKit

/// A number on iPad, typed on Apple's small number pad. iPadOS opens the full keyboard instead when a field is tapped again
/// after its pad was closed. So no touch reaches the field: the row opens it, each time with a field iPadOS has not seen.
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
        private var field = UITextField()

        init(_ number: PadNumber) {
            self.number = number
            super.init(frame: .zero)
            place(field)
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
            field.frame = bounds
            field.autoresizingMask = [.flexibleWidth, .flexibleHeight]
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
            let old = field
            if Probe.way != 2 { old.resignFirstResponder() }
            if Probe.way != 1 {
                if Probe.way == 3 { old.removeFromSuperview() }
                field = UITextField()
                place(field)
            }
            field.becomeFirstResponder()
            if Probe.way == 2 { old.removeFromSuperview() }
            // The first key replaces the old number.
            field.selectAll(nil)
        }

        @objc private func typed() { Probe.log("typed, now \(field.text ?? "")"); number.text = field.text ?? "" }

        func textFieldDidBeginEditing(_ field: UITextField) { number.editing = true }
        func textFieldDidEndEditing(_ field: UITextField) { number.editing = false }
        func textFieldShouldReturn(_ field: UITextField) -> Bool { field.resignFirstResponder() }
        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange, replacementString new: String) -> Bool { isNumber(new) }
    }
}
