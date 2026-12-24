import SwiftUI

/// The search field and the scrolling list under it that every picker shares.
struct PickerPanel<Content: View>: View {
    private let prompt: String
    @Binding private var query: String
    private let onSubmit: () -> Void
    @ViewBuilder private let content: Content
    @FocusState private var isFocused: Bool

    init(prompt: String, query: Binding<String>, onSubmit: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.prompt = prompt
        _query = query
        self.onSubmit = onSubmit
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 13)).foregroundStyle(Theme.dim)
                TextField("", text: $query)
                    .textFieldStyle(.plain).font(.system(size: 14)).foregroundStyle(Theme.ink)
                    .focused($isFocused)
                    .onSubmit(onSubmit)
                    .accessibilityLabel(prompt)
                    // macOS draws its own hint as dark as typed text.
                    .background(alignment: .leading) {
                        if query.isEmpty {
                            Text(prompt).font(.system(size: 14)).foregroundStyle(Theme.faint).allowsHitTesting(false)
                        }
                    }
            }
            .padding(14)
            Rectangle().fill(Theme.line).frame(height: 1)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) { content }
                    .padding(8)
            }
            .frame(height: 420)
        }
        .frame(width: 400)
        .background(Theme.surface)
        .onAppear { isFocused = true }
    }
}

/// The name of a group of rows.
struct PickerHeader: View {
    let title: String

    var body: some View {
        Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.dim)
            .padding(.horizontal, 10).padding(.top, 12).padding(.bottom, 4)
    }
}

/// One project or branch in a picker, with where it sits and the last time it was touched.
struct PickerRow: View {
    let symbol: String
    let title: String
    var subtitle: String? = nil
    var note: String? = nil
    var isCurrent = false
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.system(size: 13))
                    .foregroundStyle(isCurrent ? Theme.accent : Theme.dim)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 14, weight: isCurrent ? .semibold : .regular))
                        .foregroundStyle(Theme.ink).lineLimit(1).truncationMode(.middle)
                    if let subtitle {
                        Text(subtitle).font(.system(size: 12)).foregroundStyle(Theme.dim)
                            .lineLimit(1).truncationMode(.middle)
                    }
                }
                Spacer(minLength: 0)
                if let note {
                    Text(note).font(.system(size: 12)).foregroundStyle(Theme.dim).fixedSize()
                }
                if isCurrent {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(isCurrent ? Theme.selected : isHovered ? Theme.rail : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
