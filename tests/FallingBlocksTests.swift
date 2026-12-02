import Foundation

@main
struct FallingBlocksTests {
    static func main() {
        let tests: [(String, () throws -> Void)] = [
            ("ready state has a fixed empty board", ready),
            ("seeded starts and first seven-bag", sevenBag),
            ("different seeds vary the bag", seedVariation),
            ("horizontal input respects walls and stacks", movement),
            ("four rotations restore a piece", rotations),
            ("rotation kicks away from wall and floor", rotationKicks),
            ("blocked rotation cannot intersect the board", blockedRotation),
            ("hard drop locks at ghost position", hardDrop),
            ("single-line clear compacts the board", singleLine),
            ("four-line clear uses four-line scoring", fourLines),
            ("soft drop scores only actual movement", softDrop),
            ("pause freezes input and excludes idle time", pause),
            ("gravity clamps stalls and ignores invalid time", gravity),
            ("spawn obstruction ends game and restart resets", gameOver)
        ]
        do {
            for (name, test) in tests { try test(); print("PASS: \(name)") }
            print("\(tests.count) falling block tests passed")
        } catch {
            fputs("FAIL: \(error)\n", stderr)
            exit(1)
        }
    }

    private static var empty: [[Int]] { Array(repeating: Array(repeating: 0, count: 10), count: 20) }

    private static func ready() throws {
        let game = FallingBlocksGame()
        try expect(game.phase == .ready && game.board == empty, "empty ready board")
        try expect(game.activeCells.isEmpty && game.ghostCells.isEmpty, "ready has no active piece")
        try expect(game.score == 0 && game.clearedLines == 0 && game.level == 1, "initial metrics")
    }

    private static func sevenBag() throws {
        var first = FallingBlocksGame()
        var second = FallingBlocksGame()
        first.start(seed: 42)
        second.start(seed: 42)
        var pieces: [Int] = []
        for index in 0..<7 {
            try expect(first.currentPiece == second.currentPiece && first.nextPiece == second.nextPiece, "reproducible bag")
            pieces.append(first.currentPiece.rawValue)
            let direction = index % 2 == 0 ? -1 : 1
            for _ in 0..<6 { first.move(direction); second.move(direction) }
            first.hardDrop()
            second.hardDrop()
            try expect(first.board == second.board, "reproducible lock")
        }
        try expect(Set(pieces).count == 7, "every piece appears in the bag")
        try expect(first.phase == .playing, "bag exercise keeps game playable")
    }

    private static func seedVariation() throws {
        var sequences: Set<String> = []
        for seed in 1...10 {
            var game = FallingBlocksGame()
            game.start(seed: UInt64(seed))
            sequences.insert("\(game.currentPiece.rawValue)-\(game.nextPiece.rawValue)")
        }
        try expect(sequences.count > 1, "seeds produce different starts")
    }

    private static func movement() throws {
        var game = FallingBlocksGame(board: empty, piece: .o, origin: .init(x: 3, y: 0))
        for _ in 0..<20 { game.move(-1) }
        try expect(game.activeCells.map(\.x).min() == 0, "left wall")
        let left = game.activeCells
        game.move(-Int.max)
        try expect(game.activeCells == left, "huge input cannot overflow")
        for _ in 0..<20 { game.move(1) }
        try expect(game.activeCells.map(\.x).max() == 9, "right wall")
        var board = empty
        board[0][6] = 1
        var blocked = FallingBlocksGame(board: board, piece: .o, origin: .init(x: 3, y: 0))
        let original = blocked.activeCells
        blocked.move(Int.max)
        try expect(blocked.activeCells == original, "cannot move through a stack")
    }

    private static func rotations() throws {
        for piece in FallingBlocksGame.Piece.allCases {
            var game = FallingBlocksGame(board: empty, piece: piece, origin: .init(x: 3, y: 5))
            let original = Set(game.activeCells.map { "\($0.x),\($0.y)" })
            for _ in 0..<4 { game.rotate() }
            try expect(Set(game.activeCells.map { "\($0.x),\($0.y)" }) == original, "rotation cycle \(piece)")
        }
    }

    private static func rotationKicks() throws {
        var wall = FallingBlocksGame(board: empty, piece: .i, origin: .init(x: -2, y: 4), rotation: 1)
        try expect(wall.phase == .playing, "vertical I next to wall")
        wall.rotate()
        try expect(Set(wall.activeCells.map(\.y)).count == 1, "wall kick rotates horizontally")
        try expect(wall.activeCells.allSatisfy { $0.x >= 0 && $0.x < 10 }, "wall kick stays in bounds")
        var floor = FallingBlocksGame(board: empty, piece: .i, origin: .init(x: 3, y: 18))
        floor.rotate()
        try expect(Set(floor.activeCells.map(\.x)).count == 1, "floor kick rotates vertically")
        try expect(floor.activeCells.map(\.y).max() == 19, "floor kick remains above floor")
    }

    private static func blockedRotation() throws {
        var board = Array(repeating: Array(repeating: 1, count: 10), count: 20)
        let original = FallingBlocksGame.Piece.t.cells.map { FallingBlocksGame.Cell(x: $0.x + 3, y: $0.y + 5) }
        for cell in original { board[cell.y][cell.x] = 0 }
        var game = FallingBlocksGame(board: board, piece: .t, origin: .init(x: 3, y: 5))
        game.rotate()
        try expect(game.activeCells == original, "boxed-in rotation rejected")
    }

    private static func hardDrop() throws {
        var game = FallingBlocksGame(board: empty, piece: .t, origin: .init(x: 3, y: 0))
        let ghost = game.ghostCells
        try expect(ghost.map(\.y).max() == 19, "ghost rests on floor")
        game.hardDrop()
        for cell in ghost { try expect(game.board[cell.y][cell.x] == FallingBlocksGame.Piece.t.rawValue, "locked at ghost") }
        try expect(game.board.flatMap { $0 }.filter { $0 != 0 }.count == 4 && game.score > 0, "only one piece locked")
    }

    private static func singleLine() throws {
        var board = empty
        board[19] = Array(repeating: 2, count: 10)
        for x in 3...6 { board[19][x] = 0 }
        board[18][0] = 3
        var game = FallingBlocksGame(board: board, piece: .i, origin: .init(x: 3, y: 0))
        game.hardDrop()
        try expect(game.clearedLines == 1 && game.score >= 100, "single-line award")
        try expect(game.board[19][0] == 3 && game.board[0].allSatisfy { $0 == 0 }, "row above moves down; empty row inserted")
        try expect(game.board.flatMap { $0 }.filter { $0 != 0 }.count == 1, "cleared row removed")
    }

    private static func fourLines() throws {
        var board = empty
        for y in 16...19 {
            board[y] = Array(repeating: 2, count: 10)
            board[y][4] = 0
        }
        var game = FallingBlocksGame(board: board, piece: .i, origin: .init(x: 2, y: 0), rotation: 1)
        game.hardDrop()
        try expect(game.clearedLines == 4 && game.score == 832, "800 plus 16-cell hard-drop distance")
        try expect(game.board == empty, "four rows removed")
    }

    private static func softDrop() throws {
        var game = FallingBlocksGame(board: empty, piece: .o, origin: .init(x: 3, y: 17))
        game.softDrop()
        try expect(game.score == 1, "moved one row")
        game.softDrop()
        try expect(game.score == 1 && game.board[19][4] == 2, "locking adds no soft-drop point")
    }

    private static func pause() throws {
        var game = FallingBlocksGame()
        game.start(seed: 1)
        game.pause()
        let original = game.activeCells
        game.move(1); game.rotate(); game.softDrop(); game.hardDrop(); game.advance(by: 10_000)
        try expect(game.phase == .paused && game.activeCells == original && game.board == empty, "paused controls frozen")
        game.resume()
        game.advance(by: 0.01)
        try expect(game.phase == .playing && game.activeCells == original, "resume excludes pause")
        game.move(1)
        try expect(game.activeCells != original, "resume accepts input")
    }

    private static func gravity() throws {
        var game = FallingBlocksGame()
        game.start(seed: 42)
        let initial = game.activeCells
        game.advance(by: -.infinity); game.advance(by: .nan); game.advance(by: .infinity); game.advance(by: -2)
        try expect(game.activeCells == initial, "invalid time ignored")
        game.advance(by: 10_000)
        try expect(game.activeCells == initial, "stall clamped below first gravity interval")
        for _ in 0..<3 { game.advance(by: 0.25) }
        try expect(game.activeCells.map(\.y).min() == (initial.map(\.y).min() ?? 0) + 1, "elapsed foreground time drops one row")
    }

    private static func gameOver() throws {
        var board = empty
        for y in 0...1 { for x in 3...6 { board[y][x] = 1 } }
        var game = FallingBlocksGame(board: board, piece: .o, origin: .init(x: -1, y: 18))
        game.hardDrop()
        try expect(game.phase == .gameOver && game.activeCells.isEmpty && game.ghostCells.isEmpty, "blocked spawn ends game")
        let finalBoard = game.board
        game.hardDrop(); game.softDrop(); game.rotate(); game.resume(); game.move(-1); game.advance(by: 1)
        try expect(game.phase == .gameOver && game.board == finalBoard, "game-over input ignored")
        game.start(seed: 12)
        try expect(game.phase == .playing && game.board == empty && game.score == 0 && game.clearedLines == 0, "restart resets state")
    }

    private static func expect(_ value: @autoclosure () -> Bool, _ message: String) throws {
        guard value() else { throw Failure(description: message) }
    }
    private struct Failure: Error, CustomStringConvertible { let description: String }
}
