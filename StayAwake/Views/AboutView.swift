import AppKit
import SwiftUI

struct AboutView: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "1.1"
    }

    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .scaledToFit()
                .frame(width: 72, height: 72)
                .accessibilityHidden(true)

            Text("StayAwake")
                .font(.title2.weight(.semibold))

            Text(L10n.text("about.description"))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Text(L10n.format("about.version", version))
                .font(.callout)
                .foregroundStyle(.secondary)

            Divider()
                .padding(.vertical, 4)

            VStack(spacing: 3) {
                Text(L10n.text("about.noTracking"))
                Text(L10n.text("about.offline"))
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 380, height: 300)
        .accessibilityElement(children: .contain)
    }
}

struct AboutView_Previews: PreviewProvider {
    static var previews: some View {
        AboutView()
    }
}
