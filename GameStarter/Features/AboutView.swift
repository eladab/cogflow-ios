import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var hapticsEnabled = Haptics.isEnabled

    var body: some View {
        NavigationStack {
            List {
                Section("This build") {
                    identityRow("Version", value: AppIdentity.marketingVersion, identifier: "about-version")
                    identityRow("Build", value: AppIdentity.buildNumber, identifier: "about-build")
                    identityRow("Bundle ID", value: AppIdentity.bundleIdentifier, identifier: "about-bundle-id")
                }

                Section("Orbit") {
                    Text("Catch sparks and dodge cinders while you orbit the core. Replace GameCore to change the rules, and GameScene to change how they look.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Section("Feel") {
                    Toggle("Haptics", isOn: $hapticsEnabled)
                        .accessibilityIdentifier("haptics-toggle")
                }

                Section {
                    Text("The bundle identifier and Apple team ID are build settings. Debug and Release xcconfig files supply them, and CI writes Signing.xcconfig from BUNDLE_ID and APPLE_TEAM_ID.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Where identity comes from")
                }
            }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("about-done")
                        .accessibilityElement(children: .ignore)
                }
            }
        }
        .onChange(of: hapticsEnabled) { _, enabled in
            Haptics.isEnabled = enabled
        }
    }

    private func identityRow(_ title: String, value: String, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.body.monospaced())
                .textSelection(.enabled)
                .accessibilityIdentifier(identifier)
        }
        .padding(.vertical, 2)
    }
}

#Preview("About") {
    AboutView()
}
