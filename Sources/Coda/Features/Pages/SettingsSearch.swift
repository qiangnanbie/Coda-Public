import SwiftUI

struct SettingsSearch {
    private let words: [String]

    init(_ query: String) {
        words = Self.normalize(query).split(whereSeparator: \.isWhitespace).map(String.init)
    }

    var isEmpty: Bool { words.isEmpty }

    func matches(_ terms: String) -> Bool {
        if isEmpty { return true }
        let text = Self.normalize(terms).replacingOccurrences(of: " ", with: "")
        return words.allSatisfy { text.contains($0) }
    }

    private static func normalize(_ string: String) -> String {
        string.folding(options: [.caseInsensitive, .widthInsensitive], locale: .current)
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "‑", with: "")
    }
}

struct SettingsSearchField: View {
    let placeholder: LocalizedStringKey
    @Binding var query: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(placeholder, text: $query)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .submitLabel(.search)
                .accessibilityIdentifier("settingsSearch")
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("清除搜索")
            }
        }
        .frame(minHeight: 32)
    }
}

struct SettingsNoResults: View {
    var body: some View {
        VStack(spacing: 6) {
            Text("没有找到相关设置").font(.headline)
            Text("试试更短的词，比如「音质」或「歌词」")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }
}

struct SettingsIconStyle: LabelStyle {
    let tint: Color
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 26

    init(_ tint: Color) { self.tint = tint }

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 11) {
            configuration.icon
                .font(.system(size: size * 0.54, weight: .medium))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: size * 0.27))
                .accessibilityHidden(true)
            configuration.title
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Applies the reading-size preference. Layout uses the system dynamic type scale.
struct ReadingLayout: ViewModifier {
    static let sizeKey = "settings.host.sizeStep"
    static let zoomKey = "settings.host.zoomPercent"

    func body(content: Content) -> some View {
        content
    }
}
