import SwiftUI

struct CheckBox: View {
    let isOn: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(isOn ? Theme.brand : Theme.surface)
            .overlay {
                if isOn {
                    Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                } else {
                    RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.faint, lineWidth: 1.5)
                }
            }
            .frame(width: 16, height: 16)
    }
}
