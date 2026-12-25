import AppKit
import PruneCore
import QuickLookThumbnailing
import SwiftUI

/// A small picture of what is in a file, or its symbol while there is none.
struct FilePreview: View {
    @Environment(\.displayScale) private var scale
    let entry: FolderEntry
    /// As wide as there is room when nil.
    var width: CGFloat?
    let height: CGFloat
    var symbolSize: CGFloat = 34
    /// White instead of tinted, to stand out on a coloured card.
    var isOnCard = false
    @State private var image: NSImage?

    /// Reading a file that is only in iCloud would download it.
    private var hasPicture: Bool { !entry.isInCloud && [.picture, .video, .document].contains(entry.kind) }

    var body: some View {
        ZStack {
            if isOnCard { Theme.surface } else { entry.tint.opacity(0.12) }
            if let image {
                // In an overlay, so that a wide picture is cut off instead of pushing its neighbours away.
                Color.clear.overlay {
                    Image(nsImage: image).resizable().aspectRatio(contentMode: entry.kind == .document ? .fit : .fill)
                        .padding(entry.kind == .document ? 6 : 0)
                }
            } else {
                Image(systemName: entry.kind.symbol).font(.system(size: symbolSize, weight: .light)).foregroundStyle(entry.tint)
            }
            if image != nil, entry.kind == .video {
                Image(systemName: "play.fill").font(.system(size: symbolSize * 0.42)).foregroundStyle(.white)
                    .frame(width: symbolSize, height: symbolSize).background(.black.opacity(0.65), in: Circle())
            }
        }
        .frame(maxWidth: width ?? .infinity)
        .frame(height: height)
        .clipped()
        .accessibilityHidden(true)
        .task(id: entry.id) {
            image = nil
            guard hasPicture else { return }
            image = await Thumbnails.shared.picture(of: entry, height: height, scale: scale)
        }
    }
}

@MainActor
private final class Thumbnails {
    static let shared = Thumbnails()
    private let known = NSCache<NSString, NSImage>()

    init() { known.countLimit = 600 }

    func picture(of entry: FolderEntry, height: CGFloat, scale: CGFloat) async -> NSImage? {
        let key = "\(entry.id) \(entry.changedAt.timeIntervalSince1970) \(Int(height))" as NSString
        if let image = known.object(forKey: key) { return image }
        let request = QLThumbnailGenerator.Request(fileAt: entry.url, size: CGSize(width: height * 1.8, height: height * 1.3), scale: scale,
                                                   representationTypes: .thumbnail)
        guard let made = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request) else { return nil }
        known.setObject(made.nsImage, forKey: key)
        return made.nsImage
    }
}
