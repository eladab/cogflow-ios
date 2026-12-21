import GameCore
import SwiftUI

struct HUDOverlay: View {
    var model: GameModel
    var onAbout: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            topBar
            objectiveBanner
            gauges
            tutorialBanner
            Spacer(minLength: 0)
                .allowsHitTesting(false)
            if model.hud.hasJam {
                Text("Gear jam")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(GamePalette.redUI)
                    .accessibilityIdentifier("jam-label")
            }
            holdBar
            partHint
            selectionActions
            controls
            tray
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .foregroundStyle(GamePalette.creamUI)
    }

    private var topBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Cogflow")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .accessibilityIdentifier("title-label")
                Text(model.level.name)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .accessibilityIdentifier("level-name-label")
            }
            Spacer()
            Text(model.mode == .running ? "RUNNING" : "BUILD")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background((model.mode == .running ? GamePalette.greenUI : GamePalette.brassUI).opacity(0.9), in: Capsule())
                .foregroundStyle(.black)
                .accessibilityIdentifier("mode-label")
            Button("Levels") { model.openLevelSelect() }
                .accessibilityIdentifier("level-select-button")
            Button("About", action: onAbout)
                .accessibilityIdentifier("about-button")
        }
    }

    private var objectiveBanner: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(goalLine)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .accessibilityIdentifier("objective-banner")
            Text(model.mode == .running
                 ? "Marbles are live — watch the bins fill, then hold the green band."
                 : "BUILD: place parts. Marbles wait until you tap RUN.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(GamePalette.creamUI.opacity(0.8))
                .accessibilityIdentifier("mode-help")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var goalLine: String {
        let titles = model.hud.win.gauges.map(\.title).joined(separator: " · ")
        let delivered = model.hud.win.delivered
        let lost = model.hud.win.lost
        if titles.isEmpty {
            return model.level.blurb
        }
        return "Goal: \(titles)   in \(delivered)  lost \(lost)"
    }

    private var gauges: some View {
        VStack(spacing: 6) {
            ForEach(model.hud.win.gauges, id: \.binID) { gauge in
                HStack {
                    Text(gauge.title)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .frame(width: 78, alignment: .leading)
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.12))
                            Capsule()
                                .fill(gauge.inBand ? GamePalette.greenUI : GamePalette.brassUI)
                                .frame(width: max(4, proxy.size.width * gauge.value))
                            Rectangle()
                                .fill(GamePalette.greenUI.opacity(0.35))
                                .frame(width: max(2, proxy.size.width * (gauge.targetMax - gauge.targetMin)))
                                .offset(x: proxy.size.width * gauge.targetMin)
                        }
                    }
                    .frame(height: 10)
                    Text("\(Int((gauge.value * 100).rounded()))%")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .frame(width: 40, alignment: .trailing)
                }
            }
        }
        .accessibilityIdentifier("bin-gauges")
    }

    private var tutorialBanner: some View {
        Text(model.level.tutorialHint)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityIdentifier("tutorial-hint")
    }

    private var holdBar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(model.hud.win.won ? "Steady" : "Hold steady")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.12))
                    Capsule()
                        .fill(GamePalette.greenUI)
                        .frame(width: max(0, proxy.size.width * model.hud.win.holdProgress))
                }
            }
            .frame(height: 8)
        }
        .accessibilityIdentifier("hold-bar")
    }

    private var partHint: some View {
        Text(model.trayHint)
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("part-hint")
    }

    private var selectionActions: some View {
        HStack(spacing: 10) {
            Button("Rotate") { model.rotateSelected() }
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(model.selectedPartCanRotate ? GamePalette.brassUI : Color.white.opacity(0.08), in: Capsule())
                .foregroundStyle(model.selectedPartCanRotate ? .black : GamePalette.creamUI.opacity(0.45))
                .disabled(!model.selectedPartCanRotate || model.mode != .edit)
                .accessibilityIdentifier("rotate-button")

            Button("Remove") { model.removeSelected() }
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(.white.opacity(0.1), in: Capsule())
                .disabled(model.selectedPart?.isFixture != false || model.mode != .edit)
                .accessibilityIdentifier("remove-button")
        }
    }

    private var controls: some View {
        HStack(spacing: 10) {
            Button(model.mode == .running ? "EDIT" : "RUN") {
                model.toggleRun()
            }
            .font(.system(size: 18, weight: .heavy, design: .rounded))
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(model.mode == .running ? GamePalette.redUI : GamePalette.greenUI, in: Capsule())
            .foregroundStyle(.black)
            .accessibilityIdentifier("run-edit-switch")
            .accessibilityLabel(model.mode == .running ? "EDIT" : "RUN")

            Button(model.hud.speed == 2 ? "2×" : "1×") {
                model.toggleSpeed()
            }
            .font(.system(size: 16, weight: .bold, design: .rounded))
            .frame(width: 56, height: 48)
            .background(.white.opacity(0.1), in: Capsule())
            .accessibilityIdentifier("speed-toggle")

            Button("Reset") { model.resetLevel() }
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .frame(width: 72, height: 48)
                .background(.white.opacity(0.1), in: Capsule())
                .accessibilityIdentifier("reset-button")
        }
    }

    private var tray: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(model.level.tray, id: \.kind) { item in
                    let remaining = model.board.remaining(item.kind)
                    Button {
                        model.selectTray(item.kind)
                    } label: {
                        VStack(spacing: 2) {
                            Text(item.kind.displayName)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                            Text("\(remaining)")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(model.selectedTray == item.kind ? GamePalette.brassUI : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(model.selectedTray == item.kind ? .black : GamePalette.creamUI)
                    }
                    .disabled(remaining <= 0 && item.kind != .chain)
                    .accessibilityIdentifier("tray-\(item.kind.rawValue)")
                }
            }
        }
        .frame(height: 52)
        .accessibilityIdentifier("part-tray")
    }
}
