import PruneCore
import SwiftUI

/// What a size block says. The number grows with the block, and a big block gets a picture in its corner,
/// so it does not look empty.
struct BlockLabel: View {
    let name: String
    let bytes: Int64
    let symbol: String
    var ink: Color = Theme.ink
    /// The icon of the app the block belongs to, instead of the symbol.
    var icon: NSImage?
    /// The size of the whole block.
    let size: CGSize

    private var padding: CGFloat { size.width < 90 || size.height < 60 ? 6 : 10 }
    private var numberSize: CGFloat { min(max(min(size.width * 0.15, size.height * 0.2), 11), 34) }
    private var nameSize: CGFloat { numberSize > 18 ? 13.5 : 12 }
    private var showsName: Bool { size.width >= 42 && size.height >= 26 }
    private var showsNumber: Bool { size.width >= 52 && size.height >= padding * 2 + nameSize * 1.3 + numberSize * 1.25 }
    /// Only where it stays clear of the text.
    private var pictureSize: CGFloat? {
        let free = size.height - padding * 2 - nameSize * 1.3 - numberSize * 1.25 - 6
        let side = min(free, size.width * 0.45, 84)
        return side >= 22 ? side : nil
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if showsName {
                VStack(alignment: .leading, spacing: 0) {
                    Text(name).font(.system(size: nameSize, weight: .semibold)).truncationMode(.middle)
                    if showsNumber {
                        Text(ByteFormat.gigabytes(bytes))
                            .font(.system(size: numberSize, weight: numberSize > 15 ? .bold : .regular))
                            .opacity(numberSize > 15 ? 0.9 : 0.7)
                            .minimumScaleFactor(0.7)
                    }
                }
                .lineLimit(1)
                .foregroundStyle(ink)
                .padding(padding)
            }
            if !showsName {
                // Too narrow for words.
                if min(size.width, size.height) >= 20 {
                    Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(ink.opacity(0.45))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityLabel(name)
                }
            } else if let side = pictureSize {
                Group {
                    if let icon {
                        Image(nsImage: icon).resizable().frame(width: min(side, 52), height: min(side, 52))
                    } else {
                        Image(systemName: symbol).resizable().scaledToFit().fontWeight(.light)
                            .frame(width: side * 0.8, height: side * 0.8).foregroundStyle(ink.opacity(0.2))
                    }
                }
                .padding(padding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .accessibilityHidden(true)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
