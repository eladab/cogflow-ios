import GameCore
import SwiftUI

/// Controls sit on top of the scene. Empty space is left without a background so drags
/// reach SpriteKit. Cards appear only while the run is not being played.
struct HUDOverlay: View {
    var hud: HUDSnapshot
    var animationsEnabled: Bool
    var onStart: () -> Void
    var onPause: () -> Void
    var onResume: () -> Void
    var onRestart: () -> Void
    var onAbout: () -> Void

    var body: some View {
        // Color.clear declines hits. The bar and the card are the only hittable
        // layers, so a drag on the playfield reaches the scene.
        ZStack(alignment: .top) {
            Color.clear
                .allowsHitTesting(false)
            if hud.phase != .playing {
                card
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, 56)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
            topBar
        }
        .animation(animationsEnabled ? .spring(duration: 0.28) : nil, value: hud.phase)
        .foregroundStyle(GamePalette.creamUI)
    }

    private var topBar: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(hud.score)")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(animationsEnabled ? .snappy : nil, value: hud.score)
                    .accessibilityIdentifier("score-label")
                    .accessibilityLabel("Score \(hud.score)")
                if hud.combo >= 2 {
                    Text("Combo \(hud.combo)")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(GamePalette.mintUI)
                        .accessibilityIdentifier("combo-label")
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 8) {
                Text("Best \(hud.bestScore)")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .accessibilityIdentifier("best-score-label")
                    .accessibilityLabel("Best score \(hud.bestScore)")
                HStack(spacing: 10) {
                    if hud.phase == .playing {
                        iconButton("pause.fill", identifier: "pause-button", label: "Pause", action: onPause)
                    }
                    iconButton("info.circle", identifier: "about-button", label: "About", action: onAbout)
                }
            }
        }
    }

    @ViewBuilder
    private var card: some View {
        switch hud.phase {
        case .ready:
            panel {
                Text("Orbit")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .accessibilityIdentifier("title-label")
                Text("Drag around the ring to catch sparks.\nTap to flip direction. Dodge the cinders.")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.76))
                primaryButton("Start", identifier: "start-button", action: onStart)
            }
        case .paused:
            panel {
                Text("Paused")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .accessibilityIdentifier("paused-label")
                primaryButton("Resume", identifier: "resume-button", action: onResume)
                secondaryButton("Restart", identifier: "restart-button", action: onRestart)
            }
        case .gameOver:
            panel {
                Text(hud.isNewBest && hud.score > 0 ? "New best" : "Core hit")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundStyle(hud.isNewBest && hud.score > 0 ? GamePalette.goldUI : GamePalette.cinderUI)
                    .accessibilityIdentifier("game-over-title")
                Text("\(hud.score)")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .accessibilityIdentifier("game-over-score")
                Text("Best \(hud.bestScore)")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.72))
                primaryButton("Restart", identifier: "restart-button", action: onRestart)
            }
        case .playing:
            EmptyView()
        }
    }

    private func panel<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 16) {
            content()
        }
        .padding(24)
        .frame(maxWidth: 420)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.14), lineWidth: 1)
        }
        .padding(.horizontal, 8)
    }

    private func primaryButton(_ title: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
                .frame(height: 52)
        }
        .buttonStyle(.plain)
        .background(GamePalette.mintUI, in: Capsule())
        .foregroundStyle(GamePalette.inkText)
        .accessibilityIdentifier(identifier)
    }

    private func secondaryButton(_ title: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity)
                .frame(height: 52)
        }
        .buttonStyle(.plain)
        .background(.white.opacity(0.08), in: Capsule())
        .overlay {
            Capsule().stroke(.white.opacity(0.18), lineWidth: 1)
        }
        .accessibilityIdentifier(identifier)
    }

    private func iconButton(_ systemName: String, identifier: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 44, height: 44)
                .background(.white.opacity(0.08), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(label)
    }
}
