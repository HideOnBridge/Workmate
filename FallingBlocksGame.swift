import Foundation

/// A small, timer-free falling-block engine. The UI owns the clock and keyboard.
struct FallingBlocksGame {
    enum Phase { case ready, playing, paused, gameOver }
    struct Cell: Equatable { var x: Int; var y: Int }
    enum Piece: Int, CaseIterable {
        case i = 1, o, t, s, z, j, l

        var cells: [Cell] {
            let points: [(Int, Int)]
            switch self {
            case .i: points = [(0, 1), (1, 1), (2, 1), (3, 1)]
            case .o: points = [(1, 0), (2, 0), (1, 1), (2, 1)]
            case .t: points = [(1, 0), (0, 1), (1, 1), (2, 1)]
            case .s: points = [(1, 0), (2, 0), (0, 1), (1, 1)]
            case .z: points = [(0, 0), (1, 0), (1, 1), (2, 1)]
            case .j: points = [(0, 0), (0, 1), (1, 1), (2, 1)]
            case .l: points = [(2, 0), (0, 1), (1, 1), (2, 1)]
            }
            return points.map { Cell(x: $0.0, y: $0.1) }
        }
    }

    static let columns = 10
    static let rows = 20
    private(set) var board = Self.emptyBoard
    private(set) var phase: Phase = .ready
    private(set) var score = 0
    private(set) var clearedLines = 0
    private(set) var currentPiece: Piece = .t
    private(set) var nextPiece: Piece = .i
    private var origin = Cell(x: 3, y: 0)
    private var rotation = 0
    private var bag: [Piece] = []
    private var randomState: UInt64 = 0
    private var accumulatedTime = 0.0

    var level: Int { 1 + clearedLines / 10 }
    var dropInterval: Double { max(0.08, 0.8 * pow(0.82, Double(level - 1))) }
    var activeCells: [Cell] {
        guard phase == .playing || phase == .paused else { return [] }
        return cells(at: origin, rotation: rotation)
    }
    var ghostCells: [Cell] {
        guard phase == .playing || phase == .paused else { return [] }
        var landing = origin
        while fits(at: Cell(x: landing.x, y: landing.y + 1), rotation: rotation) { landing.y += 1 }
        return cells(at: landing, rotation: rotation)
    }

    init() {}

    // Internal state initializer makes boundary and line-clear rules independently testable.
    init(board: [[Int]], piece: Piece, origin: Cell, rotation: Int = 0, seed: UInt64 = 1) {
        precondition(board.count == Self.rows && board.allSatisfy { $0.count == Self.columns })
        self.board = board
        self.currentPiece = piece
        self.origin = origin
        self.rotation = ((rotation % 4) + 4) % 4
        self.randomState = seed
        nextPiece = drawPiece()
        phase = fits(at: origin, rotation: self.rotation) ? .playing : .gameOver
    }

    mutating func start(seed: UInt64 = UInt64.random(in: UInt64.min...UInt64.max)) {
        board = Self.emptyBoard
        score = 0
        clearedLines = 0
        randomState = seed
        bag = []
        accumulatedTime = 0
        origin = Cell(x: 3, y: 0)
        rotation = 0
        currentPiece = drawPiece()
        nextPiece = drawPiece()
        phase = .playing
    }

    mutating func pause() {
        guard phase == .playing else { return }
        phase = .paused
        accumulatedTime = 0
    }

    mutating func resume() {
        guard phase == .paused else { return }
        phase = .playing
        accumulatedTime = 0
    }

    mutating func move(_ dx: Int) {
        guard phase == .playing else { return }
        // Each input moves exactly one cell; callers cannot tunnel through a stack.
        let target = Cell(x: origin.x + (dx == 0 ? 0 : (dx > 0 ? 1 : -1)), y: origin.y)
        if fits(at: target, rotation: rotation) { origin = target }
    }

    mutating func rotate() {
        guard phase == .playing, currentPiece != .o else { return }
        let target = (rotation + 1) % 4
        // Gentle wall/floor kicks keep rotation usable beside the edge or a stack.
        for offset in [Cell(x: 0, y: 0), Cell(x: -1, y: 0), Cell(x: 1, y: 0),
                       Cell(x: -2, y: 0), Cell(x: 2, y: 0), Cell(x: 0, y: -1), Cell(x: 0, y: -2)] {
            let candidate = Cell(x: origin.x + offset.x, y: origin.y + offset.y)
            if fits(at: candidate, rotation: target) {
                origin = candidate
                rotation = target
                return
            }
        }
    }

    mutating func softDrop() {
        guard phase == .playing else { return }
        if stepDown() { score += 1 }
    }

    mutating func hardDrop() {
        guard phase == .playing else { return }
        while fits(at: Cell(x: origin.x, y: origin.y + 1), rotation: rotation) {
            origin.y += 1
            score += 2
        }
        lockPiece()
    }

    mutating func advance(by seconds: Double) {
        guard phase == .playing, seconds.isFinite, seconds > 0 else { return }
        // Do not catch up an entire sleep/window stall and instantly lose a game.
        accumulatedTime += min(0.25, seconds)
        while phase == .playing && accumulatedTime >= dropInterval {
            accumulatedTime -= dropInterval
            if !stepDown() { break }
        }
    }

    private static var emptyBoard: [[Int]] { Array(repeating: Array(repeating: 0, count: columns), count: rows) }

    private func cells(at origin: Cell, rotation: Int) -> [Cell] {
        let side = currentPiece == .i ? 4 : 3
        return currentPiece.cells.map { cell in
            var result = cell
            if currentPiece != .o {
                for _ in 0..<rotation { result = Cell(x: side - 1 - result.y, y: result.x) }
            }
            return Cell(x: result.x + origin.x, y: result.y + origin.y)
        }
    }

    private func fits(at position: Cell, rotation: Int) -> Bool {
        cells(at: position, rotation: rotation).allSatisfy {
            $0.x >= 0 && $0.x < Self.columns && $0.y >= 0 && $0.y < Self.rows && board[$0.y][$0.x] == 0
        }
    }

    @discardableResult
    private mutating func stepDown() -> Bool {
        let target = Cell(x: origin.x, y: origin.y + 1)
        if fits(at: target, rotation: rotation) {
            origin = target
            return true
        }
        lockPiece()
        return false
    }

    private mutating func lockPiece() {
        for cell in cells(at: origin, rotation: rotation) { board[cell.y][cell.x] = currentPiece.rawValue }
        let retained = board.filter { $0.contains(0) }
        let removed = Self.rows - retained.count
        if removed > 0 {
            let linePoints = [0, 100, 300, 500, 800]
            score += linePoints[min(4, removed)] * level
            clearedLines += removed
            board = Array(repeating: Array(repeating: 0, count: Self.columns), count: removed) + retained
        }
        currentPiece = nextPiece
        nextPiece = drawPiece()
        origin = Cell(x: 3, y: 0)
        rotation = 0
        accumulatedTime = 0
        if !fits(at: origin, rotation: rotation) { phase = .gameOver }
    }

    private mutating func drawPiece() -> Piece {
        if bag.isEmpty {
            bag = Piece.allCases
            for index in stride(from: bag.count - 1, through: 1, by: -1) {
                let destination = Int(nextRandom() % UInt64(index + 1))
                bag.swapAt(index, destination)
            }
        }
        return bag.removeLast()
    }

    private mutating func nextRandom() -> UInt64 {
        randomState &+= 0x9E3779B97F4A7C15
        var value = randomState
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }
}
