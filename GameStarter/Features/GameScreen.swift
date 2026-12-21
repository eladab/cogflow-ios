import SpriteKit
import SwiftUI

struct GameScreen: View {
    var model: GameModel
    @State private var scene: GameScene?
    @State private var showingAbout = false
    @Environment(\.scenePhase) private var scenePhase

    private var isUITest: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITesting")
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                GamePalette.background
                if let scene {
                    SpriteView(scene: scene, preferredFramesPerSecond: 60)
                        .accessibilityHidden(true)
                }
                HUDOverlay(
                    hud: model.hud,
                    animationsEnabled: !isUITest,
                    onStart: { model.start() },
                    onPause: { model.pause() },
                    onResume: { model.resume() },
                    onRestart: { model.restart() },
                    onAbout: { showingAbout = true }
                )
                .safeAreaPadding(.horizontal, 20)
                .safeAreaPadding(.top, 8)
                .safeAreaPadding(.bottom, 10)
            }
            .onAppear { adopt(size: proxy.size) }
            .onChange(of: proxy.size) { _, newSize in
                adopt(size: newSize)
            }
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingAbout) {
            AboutView()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active, !isUITest {
                model.pause()
            }
        }
    }

    private func adopt(size: CGSize) {
        guard size.width > 1, size.height > 1 else { return }
        if let scene {
            if scene.size != size {
                scene.size = size
            }
        } else {
            scene = GameScene(model: model, size: size)
        }
    }
}

#Preview("Orbit") {
    GameScreen(model: GameModel(defaults: UserDefaults(suiteName: "preview.orbit") ?? .standard))
}
