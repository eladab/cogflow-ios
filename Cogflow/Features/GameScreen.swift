import GameCore
import SpriteKit
import SwiftUI

struct GameScreen: View {
    var model: GameModel
    @State private var scene: GameScene?
    @State private var showingAbout = false

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                GamePalette.background.ignoresSafeArea()
                if let scene {
                    SpriteView(scene: scene, preferredFramesPerSecond: 60)
                        .accessibilityHidden(true)
                        .gesture(boardGesture(in: proxy.size))
                }
                HUDOverlay(
                    model: model,
                    onAbout: { showingAbout = true }
                )
                if model.showingLevelSelect {
                    LevelSelectView(
                        progress: model.progress,
                        onPick: { model.enterLevel($0) },
                        onClose: { model.closeLevelSelect() }
                    )
                    .accessibilityIdentifier("level-select-sheet")
                }
                if model.showingWin {
                    winModal
                }
            }
            .coordinateSpace(name: "game")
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
    }

    private var winModal: some View {
        VStack(spacing: 16) {
            Text("Floor clear")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .accessibilityIdentifier("win-title")
            Text("\(model.level.name) held every bin in the green.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.8))
            Button("Next floor") {
                model.dismissWin()
                model.nextLevel()
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("win-next")
            Button("Stay") { model.dismissWin() }
                .accessibilityIdentifier("win-stay")
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(32)
    }

    private func boardGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("game"))
            .onChanged { value in
                guard !model.showingLevelSelect, model.mode == .edit else { return }
                if let kind = model.selectedTray {
                    model.beginDrag(kind, at: value.location)
                    model.updateDrag(to: value.location)
                }
            }
            .onEnded { value in
                guard !model.showingLevelSelect else { return }
                let scenePoint = CGPoint(x: value.location.x, y: size.height - value.location.y)
                let cell = scene?.cell(atViewPoint: scenePoint)
                if model.dragKind != nil {
                    model.endDrag(at: value.location, cell: cell)
                } else if let cell, hypot(value.translation.width, value.translation.height) < 8 {
                    model.tapBoard(at: cell)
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
