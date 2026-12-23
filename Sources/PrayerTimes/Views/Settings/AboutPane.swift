import AppKit
import SwiftUI

enum AppLinks {
    static let website = URL(string: "https://lutfullahkabalak.github.io/prayer-times-for-mac/")!
    static let privacy = URL(string: "https://lutfullahkabalak.github.io/prayer-times-for-mac/privacy.html")!
    static let support = URL(string: "https://github.com/lutfullahkabalak/prayer-times-for-mac/issues")!
}

struct AboutPane: View {
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 96, height: 96)
                    .accessibilityHidden(true)
                Text(L10n.appName)
                    .font(.title2.weight(.semibold))
                Text(L10n.format("about.version", version))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            .padding(.top, 20)

            Form {
                LabeledContent(L10n.text("about.source"), value: L10n.text("label.source"))
                LinkRow(title: L10n.text("about.website"), url: AppLinks.website)
                LinkRow(title: L10n.text("about.privacy"), url: AppLinks.privacy)
                LinkRow(title: L10n.text("about.support"), url: AppLinks.support)
            }
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] ?? "") (\(info?["CFBundleVersion"] ?? ""))"
    }
}

private struct LinkRow: View {
    let title: String
    let url: URL

    var body: some View {
        LabeledContent(title) {
            Link(destination: url) {
                Image(systemName: "arrow.up.forward.square")
            }
            .accessibilityLabel(title)
            .help(url.absoluteString)
        }
    }
}
