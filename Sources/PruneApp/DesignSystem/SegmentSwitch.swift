import SwiftUI

/// The parts of one control, so it is clear that one of them is always on.
struct SegmentSwitch<Value: Hashable>: View {
    let label: String
    let options: [(value: Value, name: String)]
    let selection: Value
    let onPick: (Value) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.value) { option(value: $0.value, name: $0.name) }
        }
        .padding(3)
        .background(Theme.selected, in: RoundedRectangle(cornerRadius: 9))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func option(value: Value, name: String) -> some View {
        let selected = selection == value
        return Button { onPick(value) } label: {
            Text(name).font(.system(size: 12.5, weight: selected ? .semibold : .regular)).lineLimit(1)
                .foregroundStyle(selected ? Theme.ink : Theme.dim)
                .frame(maxWidth: .infinity).frame(height: 26)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 6.5).fill(Theme.raised).shadow(color: .black.opacity(0.1), radius: 1.5, y: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
