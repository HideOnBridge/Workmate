import SwiftUI

private let blockColors: [Color] = [.clear, .cyan, .yellow, .purple, .green, .pink, .blue, .orange]

struct FallingBlocksBoard: View {
    let game: FallingBlocksGame
    var body: some View {
        Canvas { context, size in
            let cell = size.width / Double(FallingBlocksGame.columns)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.07, green: 0.10, blue: 0.17)))
            var grid = Path()
            for x in 0...FallingBlocksGame.columns { grid.move(to: CGPoint(x: Double(x) * cell, y: 0)); grid.addLine(to: CGPoint(x: Double(x) * cell, y: size.height)) }
            for y in 0...FallingBlocksGame.rows { grid.move(to: CGPoint(x: 0, y: Double(y) * cell)); grid.addLine(to: CGPoint(x: size.width, y: Double(y) * cell)) }
            context.stroke(grid, with: .color(.white.opacity(0.055)), lineWidth: 0.5)
            for y in 0..<FallingBlocksGame.rows {
                for x in 0..<FallingBlocksGame.columns where game.board[y][x] != 0 {
                    tile(context, x: x, y: y, cell: cell, color: blockColors[game.board[y][x]])
                }
            }
            for point in game.ghostCells {
                let rect = CGRect(x: Double(point.x) * cell + 2, y: Double(point.y) * cell + 2, width: cell - 4, height: cell - 4)
                context.stroke(Path(roundedRect: rect, cornerRadius: 3), with: .color(blockColors[game.currentPiece.rawValue].opacity(0.65)), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
            }
            for point in game.activeCells { tile(context, x: point.x, y: point.y, cell: cell, color: blockColors[game.currentPiece.rawValue]) }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.12)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("方块棋盘")
        .accessibilityValue("得分 \(game.score)，消除 \(game.clearedLines) 行")
    }
    private func tile(_ context: GraphicsContext, x: Int, y: Int, cell: Double, color: Color) {
        let rect = CGRect(x: Double(x) * cell + 1, y: Double(y) * cell + 1, width: cell - 2, height: cell - 2)
        context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(color))
        let highlight = CGRect(x: rect.minX + 3, y: rect.minY + 2, width: rect.width - 6, height: 3)
        context.fill(Path(roundedRect: highlight, cornerRadius: 1), with: .color(.white.opacity(0.3)))
    }
}

struct BlockPiecePreview: View {
    let piece: FallingBlocksGame.Piece
    var body: some View {
        Canvas { context, size in
            let points = piece.cells
            let minX = points.map(\.x).min() ?? 0
            let minY = points.map(\.y).min() ?? 0
            let maxX = points.map(\.x).max() ?? 0
            let maxY = points.map(\.y).max() ?? 0
            let unit = min(size.width / Double(maxX - minX + 1), size.height / Double(maxY - minY + 1))
            for point in points {
                let rect = CGRect(x: Double(point.x - minX) * unit + 1, y: Double(point.y - minY) * unit + 1, width: unit - 2, height: unit - 2)
                context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(blockColors[piece.rawValue]))
            }
        }.accessibilityLabel("下一块，\(pieceName)形")
    }
    private var pieceName: String {
        switch piece { case .i: "I"; case .o: "O"; case .t: "T"; case .s: "S"; case .z: "Z"; case .j: "J"; case .l: "L" }
    }
}

struct MeadowAdventureBoard: View {
    let game: MeadowAdventure
    private let viewport = 840.0
    var body: some View {
        Canvas { context, size in
            var canvas = context
            let scale = size.width / viewport
            canvas.scaleBy(x: scale, y: scale)
            let camera = max(0, min(MeadowAdventure.worldWidth - viewport, game.player.x - 270))
            let sky = CGRect(x: 0, y: 0, width: viewport, height: MeadowAdventure.worldHeight)
            canvas.fill(Path(sky), with: .linearGradient(Gradient(colors: [Color(red: 0.72, green: 0.88, blue: 0.90), Color(red: 0.95, green: 0.96, blue: 0.82)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: 420)))
            canvas.fill(Path(ellipseIn: CGRect(x: 660 - camera * 0.04, y: 35, width: 60, height: 60)), with: .color(Color(red: 1, green: 0.96, blue: 0.68)))
            for index in 0..<7 {
                let x = Double(index) * 220 - camera * 0.14 - 30
                drawCloud(canvas, x: x, y: 65 + Double(index % 3) * 28)
            }
            for index in -1..<9 {
                let x = Double(index) * 210 - camera * 0.22
                canvas.fill(Path(ellipseIn: CGRect(x: x, y: 200 + Double(index % 2) * 30, width: 350, height: 260)), with: .color(Color(red: 0.57, green: 0.75, blue: 0.64).opacity(0.35)))
            }
            for index in 0..<15 { drawTree(canvas, x: Double(index) * 183 + 30 - camera * 0.65, y: 358, height: 130 + Double(index % 3) * 22) }
            // Water sits underneath the ground segments, making each gap readable.
            canvas.fill(Path(CGRect(x: 0, y: 380, width: viewport, height: 40)), with: .color(Color(red: 0.32, green: 0.70, blue: 0.77)))
            for index in 0..<40 {
                let x = Double(index) * 30 - (camera.truncatingRemainder(dividingBy: 30))
                canvas.fill(Path(roundedRect: CGRect(x: x, y: 392 + Double(index % 2) * 12, width: 16, height: 2), cornerRadius: 1), with: .color(.white.opacity(0.4)))
            }
            for platform in game.platforms {
                let rect = CGRect(x: platform.x - camera, y: platform.y, width: platform.width, height: platform.height)
                canvas.fill(Path(roundedRect: rect, cornerRadius: platform.height < 25 ? 5 : 0), with: .color(Color(red: 0.58, green: 0.44, blue: 0.30)))
                canvas.fill(Path(roundedRect: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: 9), cornerRadius: 4), with: .color(Color(red: 0.34, green: 0.58, blue: 0.35)))
                if platform.height > 25 {
                    for index in 0..<Int(platform.width / 25) {
                        let x = rect.minX + Double(index) * 25 + 9
                        canvas.fill(Path(ellipseIn: CGRect(x: x, y: rect.minY - 4, width: 4, height: 8)), with: .color(Color(red: 0.47, green: 0.68, blue: 0.40)))
                    }
                }
            }
            for token in game.tokens {
                let x = token.x - camera
                var leaf = Path()
                leaf.move(to: CGPoint(x: x - 8, y: token.y + 7))
                leaf.addQuadCurve(to: CGPoint(x: x + 9, y: token.y - 10), control: CGPoint(x: x - 13, y: token.y - 13))
                leaf.addQuadCurve(to: CGPoint(x: x - 8, y: token.y + 7), control: CGPoint(x: x + 14, y: token.y + 8))
                canvas.fill(leaf, with: .color(Color(red: 0.91, green: 0.65, blue: 0.20)))
                var stem = Path(); stem.move(to: CGPoint(x: x - 7, y: token.y + 7)); stem.addLine(to: CGPoint(x: x + 4, y: token.y - 4))
                canvas.stroke(stem, with: .color(Color(red: 0.59, green: 0.39, blue: 0.10)), lineWidth: 1.5)
            }
            for hazard in game.hazards {
                let rect = CGRect(x: hazard.x - camera, y: hazard.y, width: hazard.width, height: hazard.height)
                var rock = Path(); rock.move(to: CGPoint(x: rect.minX, y: rect.maxY)); rock.addLine(to: CGPoint(x: rect.minX + 5, y: rect.minY + 6)); rock.addLine(to: CGPoint(x: rect.midX + 5, y: rect.minY)); rock.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + 8)); rock.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY)); rock.closeSubpath()
                canvas.fill(rock, with: .color(Color(red: 0.40, green: 0.47, blue: 0.49)))
                canvas.fill(Path(ellipseIn: CGRect(x: rect.minX + 8, y: rect.minY + 7, width: 10, height: 4)), with: .color(.white.opacity(0.25)))
            }
            drawFlag(canvas, camera: camera)
            if game.invulnerabilityRemaining == 0 || Int(game.elapsed * 10) % 2 == 0 { drawPlayer(canvas, camera: camera) }
            if camera < 170 {
                canvas.draw(Text("森林入口  →").font(.system(size: 13, weight: .semibold)).foregroundColor(Color(red: 0.23, green: 0.38, blue: 0.29)), at: CGPoint(x: 110 - camera, y: 300))
                canvas.draw(Text("金色叶子可以收集").font(.system(size: 12)).foregroundColor(Color(red: 0.28, green: 0.43, blue: 0.33)), at: CGPoint(x: 237 - camera, y: 302))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.black.opacity(0.07)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("森林冒险场景")
        .accessibilityValue("位置 \(Int(game.player.x))，叶子 \(game.collected)，生命 \(game.lives)")
    }

    private func drawCloud(_ context: GraphicsContext, x: Double, y: Double) {
        for rect in [CGRect(x: x, y: y + 10, width: 75, height: 20), CGRect(x: x + 14, y: y, width: 35, height: 32), CGRect(x: x + 39, y: y + 5, width: 30, height: 25)] {
            context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.65)))
        }
    }
    private func drawTree(_ context: GraphicsContext, x: Double, y: Double, height: Double) {
        context.fill(Path(roundedRect: CGRect(x: x - 5, y: y - height * 0.65, width: 10, height: height * 0.65), cornerRadius: 3), with: .color(Color(red: 0.40, green: 0.49, blue: 0.35).opacity(0.5)))
        for rect in [CGRect(x: x - 38, y: y - height, width: 76, height: height * 0.64), CGRect(x: x - 50, y: y - height * 0.8, width: 100, height: height * 0.48)] {
            context.fill(Path(ellipseIn: rect), with: .color(Color(red: 0.41, green: 0.64, blue: 0.48).opacity(0.5)))
        }
    }
    private func drawFlag(_ context: GraphicsContext, camera: Double) {
        let x = game.goal.x - camera + 5
        context.fill(Path(roundedRect: CGRect(x: x, y: game.goal.y, width: 4, height: game.goal.height), cornerRadius: 2), with: .color(Color(red: 0.38, green: 0.40, blue: 0.30)))
        var flag = Path(); flag.move(to: CGPoint(x: x + 4, y: game.goal.y)); flag.addLine(to: CGPoint(x: x + 40, y: game.goal.y + 15)); flag.addLine(to: CGPoint(x: x + 4, y: game.goal.y + 30)); flag.closeSubpath()
        context.fill(flag, with: .color(game.collected >= game.requiredTokens ? .orange : .gray))
        let text = game.collected >= game.requiredTokens ? "终点" : "还差 \(game.requiredTokens - game.collected) 片叶子"
        context.draw(Text(text).font(.system(size: 12, weight: .semibold)).foregroundColor(Color(red: 0.23, green: 0.38, blue: 0.29)), at: CGPoint(x: x + 10, y: game.goal.y - 18))
    }
    private func drawPlayer(_ context: GraphicsContext, camera: Double) {
        let player = game.player
        let x = player.x - camera, y = player.y
        let bodyColor = Color(red: 0.88, green: 0.46, blue: 0.25)
        context.fill(Path(ellipseIn: CGRect(x: x - 4, y: player.bottom - 3, width: 36, height: 7)), with: .color(.black.opacity(0.12)))
        // Original little forest fox: ears, rounded coat, cream muzzle and teal scarf.
        for offset in [2.0, 18.0] {
            var ear = Path(); ear.move(to: CGPoint(x: x + offset, y: y + 11)); ear.addLine(to: CGPoint(x: x + offset + 2, y: y - 4)); ear.addLine(to: CGPoint(x: x + offset + 10, y: y + 8)); ear.closeSubpath()
            context.fill(ear, with: .color(bodyColor))
        }
        context.fill(Path(roundedRect: CGRect(x: x, y: y + 4, width: 28, height: 27), cornerRadius: 9), with: .color(bodyColor))
        context.fill(Path(ellipseIn: CGRect(x: x + 5, y: y + 13, width: 18, height: 15)), with: .color(Color(red: 1, green: 0.91, blue: 0.72)))
        let eyeShift = game.facingRight ? 2.0 : -2.0
        for offset in [8.0, 19.0] { context.fill(Path(ellipseIn: CGRect(x: x + offset + eyeShift - 1.5, y: y + 12, width: 3, height: 4)), with: .color(Color(red: 0.19, green: 0.22, blue: 0.20))) }
        context.fill(Path(ellipseIn: CGRect(x: x + 12 + eyeShift, y: y + 20, width: 4, height: 3)), with: .color(Color(red: 0.19, green: 0.22, blue: 0.20)))
        context.fill(Path(roundedRect: CGRect(x: x + 1, y: y + 27, width: 26, height: 4), cornerRadius: 2), with: .color(.teal))
        let stride = game.grounded ? sin(game.elapsed * 20) * 2 : 0
        for (offset, shift) in [(4.0, stride), (18.0, -stride)] { context.fill(Path(roundedRect: CGRect(x: x + offset, y: y + 29 + shift, width: 7, height: 5), cornerRadius: 2), with: .color(Color(red: 0.40, green: 0.29, blue: 0.23))) }
    }
}

struct GameCover: View {
    let adventure: Bool
    var body: some View {
        if adventure {
            MeadowAdventureBoard(game: MeadowAdventure()).aspectRatio(2, contentMode: .fill).clipped().accessibilityHidden(true)
        } else {
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [Color(red: 0.12, green: 0.15, blue: 0.26), Color(red: 0.23, green: 0.22, blue: 0.43)]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
                let tiles: [(Double, Double, Int)] = [(0, 3, 6), (1, 3, 6), (2, 3, 6), (0, 2, 6), (3, 3, 2), (4, 3, 2), (3, 2, 2), (4, 2, 2), (6, 0, 3), (5, 1, 3), (6, 1, 3), (7, 1, 3)]
                let unit = min(29.0, size.width / 10)
                let left = (size.width - 8 * unit) / 2
                for (x, y, color) in tiles {
                    let rect = CGRect(x: left + x * unit, y: 18 + y * unit, width: unit - 3, height: unit - 3)
                    context.fill(Path(roundedRect: rect, cornerRadius: 5), with: .color(blockColors[color]))
                }
            }.accessibilityHidden(true)
        }
    }
}
