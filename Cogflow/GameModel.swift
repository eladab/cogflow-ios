import CoreGraphics
import Foundation
import GameCore
import Observation

@Observable
final class GameModel {
    final class Simulation {
        var session: FactorySession

        init(session: FactorySession) {
            self.session = session
        }
    }

    let simulation: Simulation
    private(set) var hud: FactoryHUD
    private(set) var progress: [Int: LevelProgress]
    private(set) var showingLevelSelect: Bool
    private(set) var showingWin: Bool
    var selectedTray: PartKind?
    var dragKind: PartKind?
    var dragPoint: CGPoint?
    var chainMode: Bool
    var movingPartID: Int?
    var grabOffset: GridPoint
    var showsDragPreview: Bool

    private let defaults: UserDefaults
    private var celebratedLevel: Int?
    private var pointerStart: CGPoint?
    private var pointerStartCell: GridPoint?
    private var dragArmed = false

    init(defaults: UserDefaults = .standard) {
        let first = LevelCatalog.level(id: 1) ?? LevelCatalog.firstPour
        let session = FactorySession(level: first, seed: Self.launchSeed())
        simulation = Simulation(session: session)
        hud = session.hud
        progress = ProgressStore.load(defaults: defaults)
        showingLevelSelect = true
        showingWin = false
        selectedTray = nil
        dragKind = nil
        dragPoint = nil
        chainMode = false
        movingPartID = nil
        grabOffset = GridPoint(0, 0)
        showsDragPreview = false
        self.defaults = defaults
    }

    var level: LevelDefinition { simulation.session.level }
    var board: Board { simulation.session.board }
    var marbles: [Marble] { simulation.session.marbles }
    var power: PowerState { simulation.session.power }
    var mode: MachineMode { simulation.session.mode }
    var pendingChainID: Int? { simulation.session.pendingChainCog }
    var selectedPart: PlacedPart? {
        guard let id = hud.selectedPartID else { return nil }
        return board.part(id: id)
    }

    var selectedPartCanRotate: Bool {
        selectedPart?.kind.canRotate == true && selectedPart?.isFixture == false
    }

    var trayHint: String {
        if chainMode || selectedTray == .chain {
            if pendingChainID != nil {
                return "Chain: tap a highlighted motor, cog, or belt to finish the link"
            }
            return PartKind.chain.usageHint
        }
        if let kind = selectedTray {
            return kind.usageHint
        }
        if let part = selectedPart {
            if part.kind.canRotate {
                return "\(part.kind.displayName) selected — Rotate, drag to move, or Remove"
            }
            if part.isFixture {
                return "\(part.kind.displayName): fixture — mesh or chain from here"
            }
            return "\(part.kind.displayName) selected — drag to move or Remove"
        }
        return "Pick a part, place it on the grid, then tap RUN to pour marbles"
    }

    func openLevelSelect() {
        showingLevelSelect = true
        cancelPointer()
        if mode == .running {
            stopMachine()
        }
    }

    func closeLevelSelect() {
        showingLevelSelect = false
    }

    func enterLevel(_ id: Int) {
        guard let level = LevelCatalog.level(id: id) else { return }
        simulation.session.load(level, seed: Self.launchSeed())
        showingLevelSelect = false
        showingWin = false
        celebratedLevel = nil
        selectedTray = nil
        chainMode = false
        cancelPointer()
        publish()
    }

    func toggleRun() {
        simulation.session.toggleRun()
        cancelPointer()
        if simulation.session.mode == .running {
            Haptics.switchOn()
        }
        publish()
    }

    func stopMachine() {
        simulation.session.stopMachine()
        publish()
    }

    func toggleSpeed() {
        simulation.session.toggleSpeed()
        publish()
    }

    func resetLevel() {
        simulation.session.resetLevel()
        showingWin = false
        celebratedLevel = nil
        selectedTray = nil
        chainMode = false
        cancelPointer()
        publish()
    }

    func selectTray(_ kind: PartKind) {
        selectedTray = kind
        chainMode = kind == .chain
        movingPartID = nil
        simulation.session.selectPart(id: nil)
        if chainMode {
            simulation.session.beginChain()
        }
        publish()
    }

    func pointerDown(at point: CGPoint, cell: GridPoint?) {
        pointerStart = point
        pointerStartCell = cell
        dragArmed = false
        dragPoint = point
        movingPartID = nil
        dragKind = nil

        guard mode == .edit, !showingLevelSelect else { return }
        if chainMode || selectedTray == .chain {
            return
        }
        if let cell, let part = board.part(at: cell), !part.isFixture {
            movingPartID = part.id
            grabOffset = GridPoint(cell.x - part.origin.x, cell.y - part.origin.y)
            dragKind = part.kind
            simulation.session.selectPart(id: part.id)
            publish()
            return
        }
        if let kind = selectedTray, kind != .chain {
            dragKind = kind
        }
    }

    func pointerMoved(to point: CGPoint) {
        dragPoint = point
        guard let start = pointerStart else { return }
        if hypot(point.x - start.x, point.y - start.y) >= 8 {
            dragArmed = true
            showsDragPreview = dragKind != nil && dragKind != .chain
        }
    }

    func pointerUp(at point: CGPoint, cell: GridPoint?, translation: CGSize) {
        defer { cancelPointer(keepSelection: true) }
        guard mode == .edit, !showingLevelSelect else { return }

        let travel = hypot(translation.width, translation.height)
        if chainMode || selectedTray == .chain {
            if travel < 8, let cell {
                tapBoard(at: cell)
            }
            return
        }

        if let id = movingPartID {
            if travel >= 8, dragArmed, let cell {
                let origin = GridPoint(cell.x - grabOffset.x, cell.y - grabOffset.y)
                if simulation.session.movePart(id: id, to: origin) {
                    Haptics.snap()
                }
                publish()
            } else if let startCell = pointerStartCell {
                tapBoard(at: startCell)
            }
            return
        }

        if let kind = dragKind, kind != .chain, let cell, travel >= 8 || pointerStartCell != nil {
            if travel < 8 {
                tapBoard(at: cell)
            } else {
                place(kind, at: cell)
            }
            return
        }

        if travel < 8, let cell {
            tapBoard(at: cell)
        }
        _ = point
    }

    func beginDrag(_ kind: PartKind, at point: CGPoint) {
        dragKind = kind
        dragPoint = point
        selectedTray = kind
        chainMode = kind == .chain
    }

    func updateDrag(to point: CGPoint) {
        dragPoint = point
    }

    func endDrag(at point: CGPoint, cell: GridPoint?) {
        pointerUp(at: point, cell: cell, translation: .zero)
    }

    @discardableResult
    func place(_ kind: PartKind, at cell: GridPoint) -> Bool {
        let placed = simulation.session.place(kind, origin: cell, facing: kind.defaultFacing)
        if placed {
            Haptics.snap()
        }
        publish()
        return placed
    }

    func tapBoard(at cell: GridPoint) {
        if chainMode || selectedTray == .chain {
            let linked = simulation.session.tapCogForChain(at: cell)
            if linked, simulation.session.pendingChainCog == nil {
                Haptics.snap()
            } else {
                Haptics.rotate()
            }
            publish()
            return
        }
        if board.part(at: cell) == nil, let kind = selectedTray, kind != .chain {
            place(kind, at: cell)
            return
        }
        let before = board.part(at: cell)?.facing
        let split = board.part(at: cell)?.split
        _ = simulation.session.tapPart(at: cell)
        let after = board.part(at: cell)
        if after?.facing != before || after?.split != split {
            Haptics.rotate()
        }
        publish()
    }

    func rotateSelected() {
        if simulation.session.rotateSelected() {
            Haptics.rotate()
        }
        publish()
    }

    func removeSelected() {
        if simulation.session.removeSelected() {
            Haptics.rotate()
        }
        publish()
    }

    func tick(deltaTime: Double) {
        let wasWon = simulation.session.evaluator.won
        simulation.session.tick(deltaTime: deltaTime)
        if simulation.session.evaluator.won && !wasWon {
            let id = simulation.session.level.id
            ProgressStore.markComplete(levelID: id, stars: 3, defaults: defaults)
            progress = ProgressStore.load(defaults: defaults)
            if celebratedLevel != id {
                celebratedLevel = id
                showingWin = true
                Haptics.clear()
            }
        }
        publish()
    }

    func dismissWin() {
        showingWin = false
    }

    func nextLevel() {
        let next = min(8, simulation.session.level.id + 1)
        enterLevel(next)
    }

    private func cancelPointer(keepSelection: Bool = false) {
        dragKind = nil
        dragPoint = nil
        movingPartID = nil
        pointerStart = nil
        pointerStartCell = nil
        dragArmed = false
        showsDragPreview = false
        grabOffset = GridPoint(0, 0)
        if !keepSelection {
            // Selection lives on the session; tray choice stays until the player changes it.
        }
    }

    private func publish() {
        hud = simulation.session.hud
    }

    private static func launchSeed() -> UInt64 {
        ProcessInfo.processInfo.arguments.contains("-UITesting") ? 42 : UInt64.random(in: 1...UInt64.max)
    }
}
