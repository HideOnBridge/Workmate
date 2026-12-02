import Foundation

@main
struct MeadowAdventureTests {
    private static let spawn = MeadowAdventure.Rect(x: 64, y: 326, width: 28, height: 34)
    private static let ground = [MeadowAdventure.Rect(x: 0, y: 360, width: 2400, height: 60)]
    private static let distantGoal = MeadowAdventure.Rect(x: 2300, y: 280, width: 44, height: 80)

    static func main() {
        let tests: [(String, () throws -> Void)] = [
            ("adventure initial and restart state", initialState),
            ("adventure walking direction and world boundaries", walking),
            ("adventure jump, landing and no double jump", jumping),
            ("adventure platform sides and ceilings", solidPlatforms),
            ("adventure collects a leaf only once", collecting),
            ("adventure flag requires enough leaves", requiredLeaves),
            ("adventure win freezes simulation", winning),
            ("adventure hazards respawn with protection", hazards),
            ("adventure three lives reach game over", gameOver),
            ("adventure falling returns to safe spawn", falling),
            ("adventure pause clears held movement", pauseResume),
            ("adventure caps stalled frames and ignores invalid deltas", stalledFrames),
            ("adventure fixed-step frame-rate independence", frameRates),
            ("adventure default level can be completed without damage", fullLevel)
        ]
        do {
            for (name, test) in tests { try test(); print("PASS: \(name)") }
            print("\(tests.count) meadow adventure tests passed")
        } catch {
            fputs("FAIL: \(error)\n", stderr)
            exit(1)
        }
    }

    private static func fixture(tokens: [MeadowAdventure.Token] = [], hazards: [MeadowAdventure.Rect] = [], goal: MeadowAdventure.Rect = distantGoal, required: Int = 0, platforms: [MeadowAdventure.Rect] = ground) -> MeadowAdventure {
        MeadowAdventure(player: spawn, platforms: platforms, tokens: tokens, hazards: hazards, goal: goal, requiredTokens: required)
    }

    private static func run(_ game: inout MeadowAdventure, seconds: Double) {
        for _ in 0..<Int((seconds * 120).rounded()) { game.advance(by: 1.0 / 120.0) }
    }

    private static func initialState() throws {
        var game = MeadowAdventure()
        try expect(game.phase == .ready && game.lives == 3 && game.grounded, "ready at safe spawn")
        game.setHorizontal(1); game.jump(); game.advance(by: 1)
        try expect(game.player == spawn && game.elapsed == 0, "ready ignores input")
        game.start(); game.setHorizontal(1); run(&game, seconds: 0.5)
        game.start()
        try expect(game.player == spawn && game.elapsed == 0 && game.collected == 0, "restart resets progress")
        try expect(game.tokens.count == game.totalTokens && game.lives == 3, "restart restores leaves and lives")
    }

    private static func walking() throws {
        var game = fixture(); game.start(); game.setHorizontal(-4)
        run(&game, seconds: 1)
        try expect(game.player.x == 0 && !game.facingRight, "left boundary")
        game.setHorizontal(3); run(&game, seconds: 10)
        // Stay before the flag so the right boundary remains testable.
        try expect(game.player.x > 2100 && game.facingRight, "input is clamped to walking speed")
        var boundaryGame = fixture(goal: MeadowAdventure.Rect(x: -100, y: -100, width: 1, height: 1))
        boundaryGame.start(); boundaryGame.setHorizontal(1); run(&boundaryGame, seconds: 20)
        try expect(abs(boundaryGame.player.right - MeadowAdventure.worldWidth) < 0.001, "right boundary")
    }

    private static func jumping() throws {
        var game = fixture(); game.start(); game.jump(); run(&game, seconds: 0.2)
        try expect(!game.grounded && game.player.y < 270, "jump lifts player")
        let before = game
        game.jump()
        var control = before
        run(&game, seconds: 0.1); run(&control, seconds: 0.1)
        try expect(game.player == control.player, "airborne jump is ignored")
        run(&game, seconds: 1)
        try expect(game.grounded && abs(game.player.y - 326) < 0.001, "lands precisely on ground")
    }

    private static func solidPlatforms() throws {
        var side = fixture(platforms: ground + [.init(x: 120, y: 310, width: 40, height: 50)])
        side.start(); side.setHorizontal(1); run(&side, seconds: 1)
        try expect(abs(side.player.right - 120) < 0.001, "cannot walk through platform side")
        var ceiling = fixture(platforms: ground + [.init(x: 40, y: 275, width: 120, height: 18)])
        ceiling.start(); ceiling.jump(); run(&ceiling, seconds: 0.1)
        try expect(ceiling.player.y >= 293, "head cannot pass through platform")
        run(&ceiling, seconds: 1)
        try expect(ceiling.grounded && ceiling.player.y == 326, "returns to ground after head bump")
    }

    private static func collecting() throws {
        var game = fixture(tokens: [.init(id: 1, x: 110, y: 338)])
        game.start(); game.setHorizontal(1); run(&game, seconds: 0.3)
        try expect(game.collected == 1 && game.tokens.isEmpty, "leaf collected")
        game.setHorizontal(-1); run(&game, seconds: 0.3)
        try expect(game.collected == 1, "leaf cannot be counted again")
    }

    private static func requiredLeaves() throws {
        var game = fixture(tokens: [.init(id: 1, x: 300, y: 338)], goal: .init(x: 110, y: 280, width: 44, height: 80), required: 1)
        game.start(); game.setHorizontal(1); run(&game, seconds: 0.3)
        try expect(game.phase == .playing && game.collected == 0, "flag locked without leaf")
        run(&game, seconds: 0.8); game.setHorizontal(-1); run(&game, seconds: 1)
        try expect(game.phase == .won && game.collected == 1, "returning with leaf unlocks flag")
    }

    private static func winning() throws {
        var game = fixture(goal: .init(x: 110, y: 280, width: 44, height: 80))
        game.start(); game.setHorizontal(1); run(&game, seconds: 1)
        try expect(game.phase == .won, "goal reached")
        let position = game.player; let elapsed = game.elapsed
        game.jump(); game.setHorizontal(-1); run(&game, seconds: 5); game.pause(); game.resume()
        try expect(game.phase == .won && game.player == position && game.elapsed == elapsed, "finished game frozen")
    }

    private static func hazards() throws {
        var game = fixture(hazards: [.init(x: 64, y: 340, width: 32, height: 20)])
        game.start(); game.advance(by: 1.0 / 120.0)
        try expect(game.lives == 2 && game.player == spawn && game.invulnerabilityRemaining > 1, "hazard respawns safely")
        run(&game, seconds: 1)
        try expect(game.lives == 2, "protection prevents rapid repeated life loss")
        game.setHorizontal(1); run(&game, seconds: 0.5)
        try expect(game.lives == 2 && game.player.x > 100, "can move away while protected")
    }

    private static func gameOver() throws {
        var game = fixture(hazards: [.init(x: 64, y: 340, width: 32, height: 20)])
        game.start(); run(&game, seconds: 4)
        try expect(game.phase == .gameOver && game.lives == 0, "third hit ends run")
        let elapsed = game.elapsed; run(&game, seconds: 2)
        try expect(game.elapsed == elapsed, "game over stays frozen")
        game.start()
        try expect(game.phase == .playing && game.lives == 3 && game.invulnerabilityRemaining == 0, "restart after game over")
    }

    private static func falling() throws {
        var game = fixture(platforms: [.init(x: 0, y: 360, width: 130, height: 60)])
        game.start(); game.setHorizontal(1); run(&game, seconds: 1)
        try expect(game.lives == 2 && game.player == spawn && game.grounded, "falling returns to safe start")
    }

    private static func pauseResume() throws {
        var game = fixture(); game.start(); game.setHorizontal(1); run(&game, seconds: 0.1); game.pause()
        let position = game.player; let elapsed = game.elapsed
        game.setHorizontal(1); game.jump(); run(&game, seconds: 1)
        try expect(game.phase == .paused && game.player == position && game.elapsed == elapsed, "paused game ignores input and time")
        game.resume(); run(&game, seconds: 0.5)
        try expect(abs(game.player.x - position.x) < 0.001, "resume does not retain held direction")
    }

    private static func stalledFrames() throws {
        var game = fixture(); game.start(); game.setHorizontal(1); game.advance(by: 3600)
        try expect(abs(game.elapsed - 0.1) < 0.001 && abs(game.player.x - 86) < 0.001, "long frame limited to 100ms")
        let snapshot = game.player; let elapsed = game.elapsed
        for delta in [-1.0, Double.nan, Double.infinity, 0] { game.advance(by: delta) }
        try expect(game.player == snapshot && game.elapsed == elapsed, "invalid time ignored")
    }

    private static func frameRates() throws {
        var slow = fixture(); var fast = fixture(); slow.start(); fast.start(); slow.setHorizontal(1); fast.setHorizontal(1); slow.jump(); fast.jump()
        for _ in 0..<60 { slow.advance(by: 1.0 / 60) }
        for _ in 0..<120 { fast.advance(by: 1.0 / 120) }
        try expect(abs(slow.player.x - fast.player.x) < 0.0001 && abs(slow.player.y - fast.player.y) < 0.0001, "frame rates simulate identically")
    }

    private static func fullLevel() throws {
        var game = MeadowAdventure(); game.start()
        let jumps = [443.0, 685.0, 993.0, 1245.0, 1593.0, 1895.0]
        var nextJump = 0
        for _ in 0..<3000 where game.phase == .playing {
            game.setHorizontal(1)
            if nextJump < jumps.count, game.player.x >= jumps[nextJump], game.grounded {
                game.jump(); nextJump += 1
            }
            game.advance(by: 1.0 / 120)
        }
        try expect(game.phase == .won, "default level reaches goal; x=\(game.player.x), lives=\(game.lives), leaves=\(game.collected), phase=\(game.phase), nextJump=\(nextJump)")
        try expect(game.lives == 3 && game.collected >= game.requiredTokens, "default route collects enough leaves without damage")
    }

    private static func expect(_ value: @autoclosure () -> Bool, _ message: String) throws {
        if !value() { throw TestFailure(message: message) }
    }

    private struct TestFailure: Error, CustomStringConvertible {
        let message: String
        var description: String { message }
    }
}
