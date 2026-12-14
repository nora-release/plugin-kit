import SwiftUI

/// A native number field held to a range: it takes digits only, keeps a typed
/// number that falls inside the range at once, and on Return or leaving the
/// field moves anything outside it to the nearest end; an emptied field goes
/// back to the last value.
public struct NoraNumberField: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var width: CGFloat

    public init(value: Binding<Int>, range: ClosedRange<Int>, width: CGFloat = 120) {
        _value = value
        self.range = range
        self.width = width
    }

    @State private var text = ""
    @FocusState private var focused: Bool

    public var body: some View {
        TextField("", text: $text, prompt: Text(verbatim: "\(range.lowerBound)–\(range.upperBound)"))
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.leading)
            .monospacedDigit()
            .frame(width: width)
            .focused($focused)
            .onAppear { text = String(value) }
            .onChange(of: value) { _, newValue in
                if Int(text) != newValue {
                    text = String(newValue)
                }
            }
            .onChange(of: text) { _, typed in accept(typed) }
            .onChange(of: focused) { _, isFocused in
                if !isFocused {
                    commit()
                }
            }
            .onSubmit(commit)
    }

    private func accept(_ typed: String) {
        guard let next = NoraNumberEntry.accept(typed, current: value, range: range) else { return }
        if next.text != typed {
            text = next.text
            return
        }
        if let number = next.value {
            value = number
        }
    }

    private func commit() {
        let clamped = NoraNumberEntry.commit(text, current: value, range: range)
        value = clamped
        text = String(clamped)
    }
}

/// What a number field does with what is typed, apart from the view.
enum NoraNumberEntry {
    /// The text to show and the value to keep after `typed`: digits only, as
    /// many as the range's end has, and a number kept once it is in range.
    static func accept(_ typed: String, current: Int, range: ClosedRange<Int>) -> (text: String, value: Int?)? {
        let maxDigits = String(range.upperBound).count
        let digits = String(typed.filter(\.isASCII).filter(\.isNumber).prefix(maxDigits))
        guard digits == typed else { return (digits, nil) }
        guard let number = Int(digits), range.contains(number), number != current else { return nil }
        return (digits, number)
    }

    /// The value a field settles on when it is left: the nearest end for a
    /// number outside the range, the last value when it is empty.
    static func commit(_ text: String, current: Int, range: ClosedRange<Int>) -> Int {
        let number = Int(text) ?? current
        return min(max(number, range.lowerBound), range.upperBound)
    }
}
