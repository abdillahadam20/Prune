import PruneCore
import SwiftUI

/// Two halves of one control, so it is clear that one of them is always on.
struct LanguageSwitch: View {
    @Environment(AppState.self) private var state

    var body: some View {
        HStack(spacing: 2) {
            option(.english, "English")
            option(.indonesian, "Indonesia")
        }
        .padding(3)
        .background(Theme.selected, in: RoundedRectangle(cornerRadius: 9))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tr("Language", "Bahasa"))
    }

    private func option(_ language: Language, _ name: String) -> some View {
        let selected = state.language == language
        return Button { state.language = language } label: {
            Text(name).font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? Theme.ink : Theme.dim)
                .frame(maxWidth: .infinity).frame(height: 26)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 6.5).fill(.white).shadow(color: .black.opacity(0.1), radius: 1.5, y: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
