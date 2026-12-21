import GameCore
import SwiftUI

struct LevelSelectView: View {
    var progress: [Int: LevelProgress]
    var onPick: (Int) -> Void
    var onClose: (() -> Void)?

    var body: some View {
        NavigationStack {
            List(LevelCatalog.all) { level in
                Button {
                    onPick(level.id)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(level.id). \(level.name)")
                                .font(.headline)
                                .foregroundStyle(.primary)
                            Text(level.blurb)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if progress[level.id]?.completed == true {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(GamePalette.greenUI)
                            Text(String(repeating: "★", count: progress[level.id]?.stars ?? 1))
                                .foregroundStyle(GamePalette.brassUI)
                                .accessibilityLabel("Completed")
                        }
                    }
                }
                .accessibilityIdentifier("level-row-\(level.id)")
            }
            .navigationTitle("Cogflow")
            .toolbar {
                if let onClose {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", action: onClose)
                            .accessibilityIdentifier("level-select-done")
                    }
                }
            }
        }
        .accessibilityIdentifier("level-select")
    }
}
