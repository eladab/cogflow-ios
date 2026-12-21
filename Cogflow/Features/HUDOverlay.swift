import GameCore
import SwiftUI

struct HUDOverlay: View {
    var model: GameModel
    var onAbout: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            topBar
            gauges
            Spacer(minLength: 0)
                .allowsHitTesting(false)
            if model.hud.hasJam {
                Text("Gear jam")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(GamePalette.redUI)
                    .accessibilityIdentifier("jam-label")
            }
            holdBar
            controls
            tray
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 12)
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
            Button("Levels") { model.openLevelSelect() }
                .accessibilityIdentifier("level-select-button")
            Button("About", action: onAbout)
                .accessibilityIdentifier("about-button")
        }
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

            Button("Remove") { model.removeSelected() }
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .frame(width: 76, height: 48)
                .background(.white.opacity(0.1), in: Capsule())
                .accessibilityIdentifier("remove-button")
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
