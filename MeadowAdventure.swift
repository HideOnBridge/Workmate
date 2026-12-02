import Foundation

/// A small original platform adventure. All simulation is local and independent of wellness records.
struct MeadowAdventure {
    enum Phase { case ready, playing, paused, won, gameOver }

    struct Rect: Equatable {
        var x: Double
        var y: Double
        var width: Double
        var height: Double

        var right: Double { x + width }
        var bottom: Double { y + height }

        func intersects(_ other: Rect) -> Bool {
            x < other.right && right > other.x && y < other.bottom && bottom > other.y
        }
    }

    struct Token: Identifiable, Equatable {
        let id: Int
        let x: Double
        let y: Double
    }

    static let worldWidth = 2400.0
    static let worldHeight = 420.0
    static let groundY = 360.0
    static let walkingSpeed = 220.0

    private(set) var phase: Phase = .ready
    private(set) var player: Rect
    private(set) var collected = 0
    private(set) var lives = 3
    private(set) var elapsed = 0.0
    private(set) var grounded = true
    private(set) var facingRight = true
    private(set) var invulnerabilityRemaining = 0.0
    let platforms: [Rect]
    private(set) var tokens: [Token]
    let hazards: [Rect]
    let goal: Rect
    let requiredTokens: Int
    var totalTokens: Int { initialTokens.count }

    private let initialPlayer: Rect
    private let initialTokens: [Token]
    private var checkpoint: Rect
    private var horizontal = 0
    private var velocityY = 0.0
    private var accumulator = 0.0
    private var coyoteRemaining = 0.0
    private static let step = 1.0 / 120.0

    init() {
        self.init(
            player: Rect(x: 64, y: 326, width: 28, height: 34),
            platforms: [
                Rect(x: 0, y: 360, width: 510, height: 60),
                Rect(x: 600, y: 360, width: 460, height: 60),
                Rect(x: 1160, y: 360, width: 500, height: 60),
                Rect(x: 1760, y: 360, width: 640, height: 60),
                Rect(x: 290, y: 278, width: 130, height: 18),
                Rect(x: 820, y: 278, width: 130, height: 18),
                Rect(x: 1390, y: 278, width: 130, height: 18)
            ],
            tokens: [
                Token(id: 0, x: 220, y: 338), Token(id: 1, x: 350, y: 254),
                Token(id: 2, x: 680, y: 338), Token(id: 3, x: 885, y: 254),
                Token(id: 4, x: 980, y: 338), Token(id: 5, x: 1240, y: 338),
                Token(id: 6, x: 1455, y: 254), Token(id: 7, x: 1560, y: 338),
                Token(id: 8, x: 1850, y: 338), Token(id: 9, x: 2180, y: 338)
            ],
            hazards: [
                Rect(x: 752, y: 340, width: 32, height: 20),
                Rect(x: 1312, y: 340, width: 32, height: 20),
                Rect(x: 1962, y: 340, width: 32, height: 20)
            ],
            goal: Rect(x: 2300, y: 280, width: 44, height: 80),
            requiredTokens: 5
        )
    }

    /// Level data is injectable so collision and completion can be verified deterministically.
    init(player: Rect, platforms: [Rect], tokens: [Token], hazards: [Rect], goal: Rect, requiredTokens: Int) {
        self.player = player
        initialPlayer = player
        checkpoint = player
        self.platforms = platforms
        self.tokens = tokens
        initialTokens = tokens
        self.hazards = hazards
        self.goal = goal
        self.requiredTokens = min(tokens.count, max(0, requiredTokens))
        grounded = platforms.contains { abs($0.y - player.bottom) < 0.01 && player.right > $0.x && player.x < $0.right }
    }

    mutating func start() {
        phase = .playing
        player = initialPlayer
        checkpoint = initialPlayer
        tokens = initialTokens
        collected = 0
        lives = 3
        elapsed = 0
        velocityY = 0
        horizontal = 0
        accumulator = 0
        coyoteRemaining = 0
        invulnerabilityRemaining = 0
        facingRight = true
        grounded = platforms.contains { abs($0.y - player.bottom) < 0.01 && player.right > $0.x && player.x < $0.right }
    }

    mutating func pause() {
        guard phase == .playing else { return }
        phase = .paused
        horizontal = 0
        accumulator = 0
    }

    mutating func resume() {
        guard phase == .paused else { return }
        phase = .playing
        horizontal = 0
        accumulator = 0
    }

    mutating func setHorizontal(_ direction: Int) {
        guard phase == .playing else { return }
        horizontal = min(1, max(-1, direction))
        if horizontal != 0 { facingRight = horizontal > 0 }
    }

    mutating func jump() {
        guard phase == .playing, grounded || coyoteRemaining > 0 else { return }
        velocityY = -480
        grounded = false
        coyoteRemaining = 0
    }

    /// A stalled UI or waking Mac must not fast-forward the player into a hazard.
    mutating func advance(by seconds: Double) {
        guard phase == .playing, seconds.isFinite, seconds > 0 else { return }
        accumulator += min(seconds, 0.1)
        while accumulator + 0.000_000_1 >= Self.step, phase == .playing {
            accumulator -= Self.step
            simulateStep(Self.step)
        }
        if phase != .playing { accumulator = 0 }
    }

    private mutating func simulateStep(_ dt: Double) {
        elapsed += dt
        invulnerabilityRemaining = max(0, invulnerabilityRemaining - dt)
        coyoteRemaining = max(0, coyoteRemaining - dt)
        let wasGrounded = grounded
        let previousX = player.x
        player.x = min(Self.worldWidth - player.width, max(0, player.x + Double(horizontal) * Self.walkingSpeed * dt))
        for platform in platforms where player.intersects(platform) {
            if previousX + player.width <= platform.x + 0.001 { player.x = platform.x - player.width }
            else if previousX >= platform.right - 0.001 { player.x = platform.right }
        }

        let previousY = player.y
        velocityY = min(850, velocityY + 1350 * dt)
        player.y += velocityY * dt
        grounded = false
        for platform in platforms where player.intersects(platform) {
            if velocityY >= 0, previousY + player.height <= platform.y + 0.001 {
                player.y = platform.y - player.height
                velocityY = 0
                grounded = true
            } else if velocityY < 0, previousY >= platform.bottom - 0.001 {
                player.y = platform.bottom
                velocityY = 0
            }
        }
        if wasGrounded, !grounded, velocityY >= 0 { coyoteRemaining = 0.09 }
        if grounded { coyoteRemaining = 0.09 }

        // Only safe ground, after each gap, becomes a checkpoint.
        if grounded, abs(player.bottom - Self.groundY) < 0.01 {
            for x in [620.0, 1180.0, 1780.0] where player.x >= x && checkpoint.x < x {
                checkpoint = Rect(x: x, y: Self.groundY - player.height, width: player.width, height: player.height)
            }
        }

        let pickupArea = Rect(x: player.x - 3, y: player.y - 3, width: player.width + 6, height: player.height + 6)
        let oldCount = tokens.count
        tokens.removeAll { pickupArea.intersects(Rect(x: $0.x - 9, y: $0.y - 9, width: 18, height: 18)) }
        collected += oldCount - tokens.count

        if player.y > Self.worldHeight + 60 {
            loseLife()
        } else if invulnerabilityRemaining <= 0, hazards.contains(where: { player.intersects($0) }) {
            loseLife()
        }
        if phase == .playing, collected >= requiredTokens, player.intersects(goal) {
            phase = .won
            horizontal = 0
        }
    }

    private mutating func loseLife() {
        if invulnerabilityRemaining <= 0 { lives = max(0, lives - 1) }
        horizontal = 0
        velocityY = 0
        coyoteRemaining = 0
        if lives == 0 {
            phase = .gameOver
        } else {
            player = checkpoint
            grounded = platforms.contains { abs($0.y - player.bottom) < 0.01 && player.right > $0.x && player.x < $0.right }
            invulnerabilityRemaining = max(invulnerabilityRemaining, 1.25)
        }
    }
}
