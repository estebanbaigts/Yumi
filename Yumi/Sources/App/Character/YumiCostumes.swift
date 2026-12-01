import SwiftUI

/// What Yumi wears (`SKINS` of the island demo, and a few more), in the 100 × 84 box of the
/// mock-up. The head ones are drawn in the space of `drawTops`, so they ride the top of the
/// body; the face ones in the space of `drawProps`, so they follow the face. Each one lives a
/// little on its own (a pompom that bounces, a glint, an ear that twitches), and what sticks
/// out lags behind when he leans. They sit with his habits and scenes.
enum YumiCostumes {

    /// What a costume needs to move: the clock, the lean of the top of the body, the island colour.
    struct Moment {
        var time: CGFloat
        var lean: CGFloat
        var accent: Color
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255)
    }

    private static let white = rgb(0xF4F5F8)

    private static func polygon(_ points: [CGPoint]) -> Path {
        var p = Path()
        p.addLines(points)
        p.closeSubpath()
        return p
    }

    private static func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
    }

    private static func line(_ a: CGPoint, _ b: CGPoint) -> Path {
        var p = Path(); p.move(to: a); p.addLine(to: b); return p
    }

    /// A four-pointed sparkle.
    private static func star(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> Path {
        let k = r * 0.26
        return polygon([CGPoint(x: cx, y: cy - r), CGPoint(x: cx + k, y: cy - k), CGPoint(x: cx + r, y: cy),
                        CGPoint(x: cx + k, y: cy + k), CGPoint(x: cx, y: cy + r), CGPoint(x: cx - k, y: cy + k),
                        CGPoint(x: cx - r, y: cy), CGPoint(x: cx - k, y: cy - k)])
    }

    /// 0 most of the time, a quick 0 → 1 → 0 once every `period` seconds, lasting `length`.
    private static func flick(_ t: CGFloat, period: CGFloat, length: CGFloat, offset: CGFloat = 0) -> CGFloat {
        let p = (t + offset).truncatingRemainder(dividingBy: period)
        guard p < length else { return 0 }
        return sin(.pi * p / length)
    }

    /// A bright band sweeping across `shape` once every `period` seconds.
    private static func glint(_ shape: Path, in c: GraphicsContext, t: CGFloat, period: CGFloat, offset: CGFloat = 0, alpha: Double = 0.85) {
        let p = (t + offset).truncatingRemainder(dividingBy: period) / 0.6
        guard p < 1 else { return }
        let box = shape.boundingRect
        var g = c
        g.clip(to: shape)
        let x = box.minX - 8 + (box.width + 16) * p
        g.stroke(line(CGPoint(x: x - 4, y: box.maxY + 2), CGPoint(x: x + 4, y: box.minY - 2)),
                 with: .color(.white.opacity(alpha)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
    }

    // MARK: - Head

    static func drawHead(_ costume: YumiCostume, _ m: Moment, in c: GraphicsContext) {
        let t = m.time
        // What sticks out lags behind the lean, then catches up
        let lag = -m.lean * 0.22
        switch costume {
        case .beanie:
            var dome = Path()
            dome.move(to: CGPoint(x: 17, y: 24))
            dome.addQuadCurve(to: CGPoint(x: 83, y: 24), control: CGPoint(x: 50 + lag * 0.4, y: -16))
            dome.closeSubpath()
            c.fill(dome, with: .color(m.accent))
            let band = CGRect(x: 14, y: 17, width: 72, height: 10)
            c.fill(Path(roundedRect: band, cornerRadius: 5), with: .color(white))
            var ribs = c
            ribs.clip(to: Path(roundedRect: band, cornerRadius: 5))
            for x in stride(from: CGFloat(19), through: 82, by: 5) {
                ribs.stroke(line(CGPoint(x: x, y: 17), CGPoint(x: x, y: 27)), with: .color(rgb(0xC9CCD8)), lineWidth: 1)
            }
            // The pompom bounces on its own and swings when he leans
            let bounce = abs(sin(t * 3.2)) * 2.2
            c.fill(circle(50 + lag, -6 - bounce, 6.5), with: .color(white))
            c.fill(circle(48 + lag, -8 - bounce, 2.2), with: .color(.white))

        case .crown:
            let crown = polygon([CGPoint(x: 27, y: 14), CGPoint(x: 31, y: -7), CGPoint(x: 41, y: 5), CGPoint(x: 50, y: -11),
                                 CGPoint(x: 59, y: 5), CGPoint(x: 69, y: -7), CGPoint(x: 73, y: 14)])
            c.fill(crown, with: .linearGradient(Gradient(colors: [rgb(0xFFE27A), rgb(0xFFC21A)]),
                                                startPoint: CGPoint(x: 50, y: -11), endPoint: CGPoint(x: 50, y: 14)))
            c.stroke(crown, with: .color(rgb(0xE0A800)), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
            glint(crown, in: c, t: t, period: 3.4)
            c.fill(circle(50, 6, 2.6), with: .color(rgb(0xFF5D8F)))
            c.fill(circle(36, 9, 1.8), with: .color(rgb(0x5B8CFF)))
            c.fill(circle(64, 9, 1.8), with: .color(rgb(0x5B8CFF)))
            // The points twinkle in turn
            for (i, tip) in [CGPoint(x: 31, y: -7), CGPoint(x: 50, y: -11), CGPoint(x: 69, y: -7)].enumerated() {
                let k = flick(t, period: 2.4, length: 0.5, offset: CGFloat(i) * 0.8)
                if k > 0.01 { c.fill(star(tip.x, tip.y - 3, 4 * k), with: .color(.white)) }
            }

        case .cat:
            let ears: [(base: CGPoint, points: [CGPoint], inner: [CGPoint], offset: CGFloat)] = [
                (CGPoint(x: 28, y: 19), [CGPoint(x: 16, y: 26), CGPoint(x: 20, y: -4), CGPoint(x: 40, y: 12)],
                 [CGPoint(x: 22, y: 18), CGPoint(x: 23, y: 4), CGPoint(x: 33, y: 12)], 0),
                (CGPoint(x: 72, y: 19), [CGPoint(x: 84, y: 26), CGPoint(x: 80, y: -4), CGPoint(x: 60, y: 12)],
                 [CGPoint(x: 78, y: 18), CGPoint(x: 77, y: 4), CGPoint(x: 67, y: 12)], 1.9),
            ]
            for (i, ear) in ears.enumerated() {
                // Now and then an ear twitches
                let side: CGFloat = i == 0 ? -1 : 1
                let twitch = flick(t, period: 4.3, length: 0.28, offset: ear.offset) * 14 * side + lag * 0.6
                var e = c
                e.translateBy(x: ear.base.x, y: ear.base.y)
                e.rotate(by: .degrees(Double(twitch)))
                e.translateBy(x: -ear.base.x, y: -ear.base.y)
                let path = polygon(ear.points)
                e.fill(path, with: .color(.black))
                e.stroke(path, with: .color(m.accent), style: StrokeStyle(lineWidth: 3, lineJoin: .round))
                e.fill(polygon(ear.inner), with: .color(rgb(0xFF8FC8)))
            }

        case .witch:
            c.fill(Path(ellipseIn: CGRect(x: 14, y: 8, width: 72, height: 12)), with: .color(rgb(0x2B2140)))
            // The cone sways and its tip curls the other way
            let sway = sin(t * 1.4) * 3 + lag
            let tip = CGPoint(x: 60 + sway, y: -30)
            c.fill(polygon([CGPoint(x: 31, y: 14), tip, CGPoint(x: 69, y: 14)]), with: .color(rgb(0x3A2B5C)))
            c.stroke(line(CGPoint(x: 33, y: 9), CGPoint(x: 67, y: 9)), with: .color(m.accent), lineWidth: 4)
            var curl = Path()
            curl.move(to: tip)
            curl.addQuadCurve(to: CGPoint(x: tip.x + 9 + sway * 0.4, y: -20), control: CGPoint(x: tip.x + 8, y: -28))
            c.stroke(curl, with: .color(rgb(0x3A2B5C)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            let k = flick(t, period: 2.8, length: 0.7)
            if k > 0.01 { c.fill(star(tip.x + 13, -24, 3.5 * k), with: .color(rgb(0xFFE27A))) }

        case .halo:
            // It floats, and its light breathes
            let lift = sin(t * 2) * 1.6
            let ring = Path(ellipseIn: CGRect(x: 28 + lag * 0.5, y: -13.5 + lift, width: 44, height: 11))
            var glow = c
            glow.opacity = 0.18 + 0.14 * Double((sin(t * 2.6) + 1) / 2)
            glow.stroke(ring, with: .color(rgb(0xFFE27A)), lineWidth: 8)
            c.stroke(ring, with: .color(rgb(0xFFE27A)), lineWidth: 3.2)

        case .flower:
            var flower = c
            flower.translateBy(x: 70 + lag * 0.5, y: 8 + sin(t * 1.8) * 0.8)
            flower.rotate(by: .degrees(Double(t * 18)))
            for angle in stride(from: 0.0, to: 360.0, by: 72.0) {
                var petal = flower
                petal.rotate(by: .degrees(angle))
                petal.fill(Path(ellipseIn: CGRect(x: -4.2, y: -12, width: 8.4, height: 12)), with: .color(rgb(0xFF9AC8)))
            }
            flower.fill(circle(0, 0, 3.6), with: .color(rgb(0xFFD24A)))

        case .party:
            let tip = CGPoint(x: 60 + lag, y: -26)
            let cone = polygon([CGPoint(x: 36, y: 13), tip, CGPoint(x: 66, y: 9)])
            c.fill(cone, with: .color(m.accent))
            var stripes = c
            stripes.clip(to: cone)
            for y in stride(from: CGFloat(-20), through: 12, by: 9) {
                stripes.stroke(line(CGPoint(x: 30, y: y + 8), CGPoint(x: 72, y: y)), with: .color(.white.opacity(0.85)), lineWidth: 2.6)
            }
            let bounce = abs(sin(t * 3.6)) * 1.8
            c.fill(circle(tip.x, tip.y - 2 - bounce, 4.2), with: .color(rgb(0xFFD24A)))
            // Confetti falling round the head, each on its own loop
            let colours: [UInt32] = [0xFF6FB5, 0x64D2FF, 0xFFD24A, 0x30D158, 0x8B6CFF]
            for i in 0..<7 {
                let p = (t / 2.4 + CGFloat(i) * 0.37).truncatingRemainder(dividingBy: 1)
                let x = 12 + CGFloat((i * 37) % 76) + sin(t * 2 + CGFloat(i)) * 3
                var bit = c
                bit.opacity = Double(sin(.pi * p))
                bit.translateBy(x: x, y: -30 + p * 46)
                bit.rotate(by: .degrees(Double(t * 200 + CGFloat(i) * 40)))
                bit.fill(Path(CGRect(x: -1.4, y: -0.8, width: 2.8, height: 1.6)), with: .color(rgb(colours[i % colours.count])))
            }

        case .unicorn:
            let horn = polygon([CGPoint(x: 42, y: 13), CGPoint(x: 50 + lag * 0.6, y: -32), CGPoint(x: 58, y: 13)])
            // A rainbow that runs up the horn
            let shift = (t * 0.35).truncatingRemainder(dividingBy: 1)
            let hues: [Color] = [rgb(0xFF6FB5), rgb(0xFFD24A), rgb(0x30D158), rgb(0x64D2FF), rgb(0x8B6CFF), rgb(0xFF6FB5)]
            c.fill(horn, with: .linearGradient(Gradient(colors: hues), startPoint: CGPoint(x: 50, y: 12 + 38 * shift),
                                               endPoint: CGPoint(x: 50, y: -26 - 38 * (1 - shift))))
            var spiral = c
            spiral.clip(to: horn)
            for y in stride(from: CGFloat(-20), through: 10, by: 7) {
                spiral.stroke(line(CGPoint(x: 40, y: y + 4), CGPoint(x: 60, y: y)), with: .color(.white.opacity(0.55)), lineWidth: 1.4)
            }
            for (i, s) in [CGPoint(x: 38, y: -18), CGPoint(x: 62, y: -12), CGPoint(x: 56, y: -30)].enumerated() {
                let k = flick(t, period: 1.9, length: 0.6, offset: CGFloat(i) * 0.63)
                if k > 0.01 { c.fill(star(s.x + lag * 0.6, s.y, 3.8 * k), with: .color(.white)) }
            }

        case .antennae:
            for sd: CGFloat in [-1, 1] {
                let base = CGPoint(x: 50 + sd * 14, y: 12)
                let tip = CGPoint(x: 50 + sd * 22 + lag * 1.2 + sin(t * 2.2 + sd) * 2,
                                  y: -18 + sin(t * 3 + sd * 1.3) * 1.6)
                var stem = Path()
                stem.move(to: base)
                stem.addQuadCurve(to: tip, control: CGPoint(x: 50 + sd * 12, y: -4))
                c.stroke(stem, with: .color(m.accent), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                var glow = c
                glow.opacity = 0.2 + 0.2 * Double((sin(t * 3.4 + sd) + 1) / 2)
                glow.fill(circle(tip.x, tip.y, 8), with: .color(m.accent))
                c.fill(circle(tip.x, tip.y, 4.2), with: .color(m.accent))
                c.fill(circle(tip.x - 1.3, tip.y - 1.3, 1.3), with: .color(.white))
            }

        case .bow:
            var bow = c
            bow.translateBy(x: 72 + lag * 0.4, y: 10)
            bow.rotate(by: .degrees(Double(14 + sin(t * 2.2) * 6)))
            let pink = GraphicsContext.Shading.color(rgb(0xFF6FB5))
            for sd: CGFloat in [-1, 1] {
                var loop = bow
                loop.rotate(by: .degrees(Double(sd * 18)))
                loop.fill(Path(ellipseIn: CGRect(x: sd < 0 ? -15 : 1, y: -5.5, width: 14, height: 11)), with: pink)
                loop.fill(Path(ellipseIn: CGRect(x: sd < 0 ? -11 : 4, y: -2.5, width: 6, height: 5)), with: .color(rgb(0xC9407F)))
            }
            bow.fill(Path(roundedRect: CGRect(x: -3.2, y: -3.6, width: 6.4, height: 7.2), cornerRadius: 2.4), with: .color(rgb(0xE5508F)))

        case .pirate:
            var scarf = Path()
            scarf.move(to: CGPoint(x: 14, y: 24))
            scarf.addQuadCurve(to: CGPoint(x: 86, y: 22), control: CGPoint(x: 50, y: -10))
            scarf.closeSubpath()
            c.fill(scarf, with: .color(rgb(0xE5484D)))
            var dots = c
            dots.clip(to: scarf)
            for p in [CGPoint(x: 32, y: 12), CGPoint(x: 48, y: 6), CGPoint(x: 64, y: 9), CGPoint(x: 40, y: 18), CGPoint(x: 58, y: 18)] {
                dots.fill(circle(p.x, p.y, 1.8), with: .color(white))
            }
            // The knot's tails flutter
            for (i, len) in [CGFloat(14), 11].enumerated() {
                var tail = c
                tail.translateBy(x: 85, y: 20)
                tail.rotate(by: .degrees(Double(20 + CGFloat(i) * 22 + sin(t * 5 + CGFloat(i)) * 9 - lag * 2)))
                tail.fill(polygon([CGPoint(x: 0, y: -2.5), CGPoint(x: len, y: 0), CGPoint(x: 0, y: 2.5)]), with: .color(rgb(0xC93A3F)))
            }
            c.fill(circle(85, 20, 3), with: .color(rgb(0xC93A3F)))

        case .none, .glasses, .mustache:
            break
        }
    }

    // MARK: - Face

    /// On the face. The eyes sit on a sphere and slide when the head turns (`drawFace`):
    /// what is worn on the face slides with them.
    static func drawFace(_ costume: YumiCostume, _ m: Moment, yaw: CGFloat, pitch: CGFloat, eyesScale: CGFloat,
                         in context: GraphicsContext) {
        let t = m.time
        var c = context
        // The middle of the face moves as the middle of the eyes does
        c.concatenate(YumiFaceTurn.face(yaw: yaw, pitch: pitch))

        /// The context of one eye, exactly where `drawFace` puts it.
        func eye(_ sd: CGFloat) -> GraphicsContext {
            var e = context
            e.translateBy(x: 50, y: 45)
            e.scaleBy(x: eyesScale, y: eyesScale)
            e.translateBy(x: -50, y: -45)
            e.concatenate(YumiFaceTurn.eye(sd, yaw: yaw, pitch: pitch))
            return e
        }

        switch costume {
        case .cat:
            var w = c
            w.opacity = 0.7
            let wiggle = sin(t * 2.6) * 1.2
            var whiskers = Path()
            for (a, b) in [((22, 58), (10, 58)), ((23, 62), (12, 65)), ((78, 58), (90, 58)), ((77, 62), (88, 65))] {
                whiskers.move(to: CGPoint(x: a.0, y: a.1))
                whiskers.addLine(to: CGPoint(x: CGFloat(b.0), y: CGFloat(b.1) + wiggle))
            }
            w.stroke(whiskers, with: .color(.white), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))

        case .glasses:
            let style = StrokeStyle(lineWidth: 2.2)
            for (i, sd) in [CGFloat(-1), 1].enumerated() {
                let lens = eye(sd)
                lens.stroke(circle(0, 0, 12), with: .color(white), style: style)
                glint(circle(0, 0, 11), in: lens, t: t, period: 4.2, offset: CGFloat(i) * 0.12, alpha: 0.6)
            }
            var bridge = Path()
            bridge.move(to: CGPoint(x: 49, y: 44))
            bridge.addQuadCurve(to: CGPoint(x: 51, y: 44), control: CGPoint(x: 50, y: 42))
            c.stroke(bridge, with: .color(white), style: style)

        case .mustache:
            // The tips twitch now and then
            var m = c
            let twitch = 1 + 0.08 * flick(t, period: 3.1, length: 0.35)
            m.translateBy(x: 50, y: 60)
            m.scaleBy(x: twitch, y: 1 / twitch)
            m.translateBy(x: -50, y: -60)
            var p = Path()
            p.move(to: CGPoint(x: 50, y: 60))
            p.addCurve(to: CGPoint(x: 33, y: 59), control1: CGPoint(x: 46, y: 56), control2: CGPoint(x: 38, y: 55))
            p.addCurve(to: CGPoint(x: 42, y: 63), control1: CGPoint(x: 37, y: 59), control2: CGPoint(x: 40, y: 62))
            p.addCurve(to: CGPoint(x: 50, y: 60), control1: CGPoint(x: 45, y: 64), control2: CGPoint(x: 48, y: 63))
            p.addCurve(to: CGPoint(x: 58, y: 63), control1: CGPoint(x: 52, y: 63), control2: CGPoint(x: 55, y: 64))
            p.addCurve(to: CGPoint(x: 67, y: 59), control1: CGPoint(x: 60, y: 62), control2: CGPoint(x: 63, y: 59))
            p.addCurve(to: CGPoint(x: 50, y: 60), control1: CGPoint(x: 62, y: 55), control2: CGPoint(x: 54, y: 56))
            p.closeSubpath()
            m.fill(p, with: .color(white))

        case .pirate:
            // The patch on his left eye, and its strap
            c.stroke(line(CGPoint(x: 12, y: 30), CGPoint(x: 88, y: 38)), with: .color(rgb(0x1A1A1F)), lineWidth: 2.2)
            let patch = eye(-1)
            patch.fill(Path(ellipseIn: CGRect(x: -11, y: -12, width: 22, height: 24)), with: .color(rgb(0x1A1A1F)))
            patch.stroke(Path(ellipseIn: CGRect(x: -11, y: -12, width: 22, height: 24)), with: .color(rgb(0x3A3A42)), lineWidth: 1.2)

        default:
            break
        }
    }

    // MARK: - Neck (the iPhone companion)

    /// A point on the quadratic curve a → b bent by `control`, at `t` in 0…1.
    private static func onCurve(_ a: CGPoint, _ control: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        let u = 1 - t
        return CGPoint(x: u * u * a.x + 2 * u * t * control.x + t * t * b.x,
                       y: u * u * a.y + 2 * u * t * control.y + t * t * b.y)
    }

    /// What he wears round the neck, in the space of the body (the pose), low on it where the
    /// face ends. `body` is his outline: the band is cut to it, a little wider, so it wraps
    /// him whatever his width, height and lean. `h` is his height, `yaw` turns the front
    /// pieces (a knot, a pendant) with the head, `drop` lowers it with the face.
    static func drawNeck(_ neck: YumiNeckwear, _ m: Moment, body: Path, h: CGFloat, yaw: CGFloat, drop: CGFloat,
                         in c: GraphicsContext) {
        let t = m.time
        // Where the body is widest, and starts to round off towards its base (`bodyPath`)
        let y0 = 76 - 14 * pow(h, 0.7) + 2 + drop
        let cx = 50 + m.lean * 0.12
        // The front pieces slide as the face turns, a little less than the eyes
        let fx = sin(yaw) * 14
        let lag = -m.lean * 0.25
        var wrap = c
        wrap.clip(to: body.union(body.strokedPath(StrokeStyle(lineWidth: 4.4))))

        /// A band round him, `thick` units, sagging in the middle as it goes round the front.
        func band(_ top: CGFloat, _ thick: CGFloat, sag: CGFloat = 6) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: -24, y: top - 3))
            p.addQuadCurve(to: CGPoint(x: 124, y: top - 3), control: CGPoint(x: cx + fx * 0.4, y: top + sag))
            p.addLine(to: CGPoint(x: 124, y: top - 3 + thick))
            p.addQuadCurve(to: CGPoint(x: -24, y: top - 3 + thick), control: CGPoint(x: cx + fx * 0.4, y: top + sag + thick))
            p.closeSubpath()
            return p
        }

        switch neck {
        case .scarf:
            let red = rgb(0xFF5D6C), cream = rgb(0xFFE6C7), rib = rgb(0xD9404F)
            let knit = band(y0, 8.5)
            wrap.fill(knit, with: .color(red))
            var stripes = wrap
            stripes.clip(to: knit)
            // Two-tone: a cream stripe every few stitches, and the ribs of the knit
            for x in stride(from: CGFloat(-20), through: 120, by: 11) {
                stripes.fill(Path(CGRect(x: x, y: y0 - 6, width: 4, height: 20)), with: .color(cream))
            }
            for x in stride(from: CGFloat(-18), through: 120, by: 2.75) {
                var r = stripes
                r.opacity = 0.28
                r.stroke(line(CGPoint(x: x, y: y0 - 6), CGPoint(x: x, y: y0 + 14)), with: .color(rib), lineWidth: 0.7)
            }
            // The end hangs in front and trails behind when he leans, then catches up
            let pivot = CGPoint(x: cx + 13 + fx, y: y0 + 4.5)
            let swingBy = max(-28, min(28, m.lean * 0.9 + sin(t * 1.7) * 3))
            let end = swing(c, about: pivot, degrees: swingBy)
            let tail = Path(roundedRect: CGRect(x: pivot.x - 3.6, y: pivot.y - 1, width: 7.2, height: 13), cornerRadius: 1.6)
            end.fill(tail, with: .color(red))
            var tailStripes = end
            tailStripes.clip(to: tail)
            for y in [pivot.y + 2.5, pivot.y + 7.5] {
                tailStripes.fill(Path(CGRect(x: pivot.x - 4, y: y, width: 8, height: 2.4)), with: .color(cream))
            }
            for i in 0..<3 {
                let x = pivot.x - 2.4 + CGFloat(i) * 2.4
                end.stroke(line(CGPoint(x: x, y: pivot.y + 12), CGPoint(x: x + sin(t * 4 + CGFloat(i)) * 0.5, y: pivot.y + 14.4)),
                           with: .color(cream), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
            }
            // The fold where it wraps round
            c.fill(Path(ellipseIn: CGRect(x: pivot.x - 4.6, y: pivot.y - 3.6, width: 9.2, height: 5.6)), with: .color(rib))

        case .bowtie:
            let center = CGPoint(x: cx + fx, y: y0 + 3.2)
            // Now and then it gives a little wiggle
            let wiggle = flick(t, period: 3.7, length: 0.45) * 9 + lag * 0.4
            let bow = swing(c, about: center, degrees: wiggle)
            let pink = rgb(0xFF4D8D), deep = rgb(0xC92E68)
            for sd: CGFloat in [-1, 1] {
                var wing = Path()
                wing.move(to: center)
                wing.addQuadCurve(to: CGPoint(x: center.x + sd * 10, y: center.y - 5.2), control: CGPoint(x: center.x + sd * 5, y: center.y - 4.6))
                wing.addQuadCurve(to: CGPoint(x: center.x + sd * 10, y: center.y + 5.2), control: CGPoint(x: center.x + sd * 12, y: center.y))
                wing.addQuadCurve(to: center, control: CGPoint(x: center.x + sd * 5, y: center.y + 4.6))
                wing.closeSubpath()
                bow.fill(wing, with: .color(pink))
                bow.stroke(line(CGPoint(x: center.x + sd * 3.4, y: center.y - 1), CGPoint(x: center.x + sd * 7.4, y: center.y - 2.6)),
                           with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            }
            bow.fill(Path(roundedRect: CGRect(x: center.x - 2.6, y: center.y - 3, width: 5.2, height: 6), cornerRadius: 1.8), with: .color(deep))

        case .bandana:
            let blue = rgb(0x3D7BFF), dark = rgb(0x2A5BD0)
            wrap.fill(band(y0 - 0.5, 4.2, sag: 5), with: .color(dark))
            // The triangle hangs in front; its tip trails behind the lean and sways
            let left = CGPoint(x: cx + fx - 15, y: y0 + 1)
            let right = CGPoint(x: cx + fx + 15, y: y0 + 1)
            let tip = CGPoint(x: cx + fx + lag + sin(t * 1.5) * 0.8, y: y0 + 15)
            var cloth = Path()
            cloth.move(to: left)
            cloth.addQuadCurve(to: right, control: CGPoint(x: cx + fx, y: y0 + 4))
            cloth.addQuadCurve(to: tip, control: CGPoint(x: right.x - 3, y: y0 + 9))
            cloth.addQuadCurve(to: left, control: CGPoint(x: left.x + 3, y: y0 + 9))
            cloth.closeSubpath()
            c.fill(cloth, with: .color(blue))
            var dots = c
            dots.clip(to: cloth)
            for (i, d) in [(-8.0, 4.5), (0.0, 6.0), (8.0, 4.5), (-4.0, 10.0), (4.0, 10.0), (0.0, 13.5)].enumerated() {
                let r: CGFloat = i % 2 == 0 ? 1.3 : 1
                dots.fill(circle(cx + fx + CGFloat(d.0) + lag * CGFloat(d.1) / 15, y0 + CGFloat(d.1), r), with: .color(white))
            }
            c.stroke(cloth, with: .color(dark), style: StrokeStyle(lineWidth: 0.9, lineJoin: .round))

        case .necklace:
            let a = CGPoint(x: -10, y: y0 - 4), b = CGPoint(x: 110, y: y0 - 4)
            let control = CGPoint(x: cx + fx * 0.4, y: y0 + 9)
            var string = Path()
            string.move(to: a)
            string.addQuadCurve(to: b, control: control)
            wrap.stroke(string, with: .color(rgb(0xE8D9A8)), lineWidth: 0.9)
            // Small beads along the string, in soft colours
            let beads: [UInt32] = [0xFF8FC8, 0xFFD24A, 0x64D2FF, 0xB79CFF]
            for i in 0...26 {
                let p = onCurve(a, control, b, CGFloat(i) / 26)
                wrap.fill(circle(p.x, p.y, 1.7), with: .color(rgb(beads[i % beads.count])))
                wrap.fill(circle(p.x - 0.5, p.y - 0.5, 0.55), with: .color(.white.opacity(0.7)))
            }
            // The pendant swings below the middle of the string
            let hook = onCurve(a, control, b, 0.5)
            let pendant = swing(c, about: hook, degrees: max(-25, min(25, m.lean * 0.8 + sin(t * 1.9) * 4)))
            let gem = polygon([CGPoint(x: hook.x, y: hook.y + 1.6), CGPoint(x: hook.x + 3.6, y: hook.y + 5),
                               CGPoint(x: hook.x, y: hook.y + 10), CGPoint(x: hook.x - 3.6, y: hook.y + 5)])
            pendant.fill(gem, with: .linearGradient(Gradient(colors: [rgb(0xFFE27A), rgb(0xFFB020)]),
                                                    startPoint: CGPoint(x: hook.x, y: hook.y + 1.6),
                                                    endPoint: CGPoint(x: hook.x, y: hook.y + 10)))
            glint(gem, in: pendant, t: t, period: 3.6, alpha: 0.8)
        }
    }

    // MARK: - Growth (the iPhone companion)

    /// Highest point of a costume worn on the head, in the space of `drawTops` (the top of the
    /// body is at y 8): what floats above his head goes above it.
    private static func headTop(_ costume: YumiCostume) -> CGFloat {
        switch costume {
        case .none, .glasses, .mustache: return 8
        case .beanie:   return -15
        case .crown:    return -12
        case .cat:      return -4
        case .witch:    return -30
        case .halo:     return -14
        case .flower:   return -4
        case .party:    return -32
        case .unicorn:  return -34
        case .antennae: return -26
        case .bow:      return 4
        case .pirate:   return 7
        }
    }

    /// Rotates `c` by `degrees` about `pivot`, keeping its coordinates (and its gradients) in place.
    private static func swing(_ c: GraphicsContext, about pivot: CGPoint, degrees: CGFloat) -> GraphicsContext {
        var s = c
        s.translateBy(x: pivot.x, y: pivot.y)
        s.rotate(by: .degrees(Double(degrees)))
        s.translateBy(x: -pivot.x, y: -pivot.y)
        return s
    }

    /// The sparkle of the renderer, centred on (x, y), `size` times its 10 units.
    private static func sparkle(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat) -> Path {
        YumiRenderer.star.applying(CGAffineTransform(a: size, b: 0, c: 0, d: size, tx: x, ty: y))
    }

    /// What grows on his head, in the space of `drawTops`: the baby's sprout, the savant's
    /// antenna, the adult's floating stars. `rim` is his rim gradient across the body.
    /// The sprout and the antenna hide under a costume that covers the top of the head.
    static func drawGrowthHead(_ growth: YumiGrowth, wearing costume: YumiCostume, _ m: Moment,
                               rim: GraphicsContext.Shading, in c: GraphicsContext) {
        let t = m.time
        let lag = -m.lean * 0.22
        let bare = !costume.onHead || costume == .bow || costume == .flower || costume == .cat

        if growth == .baby, bare {
            // A small curl of light, swaying
            let s = swing(c, about: CGPoint(x: 50, y: 9), degrees: lag * 1.4 + sin(t * 1.7) * 5)
            var sprout = Path()
            sprout.move(to: CGPoint(x: 50, y: 9))
            sprout.addCurve(to: CGPoint(x: 58.5, y: 0.4), control1: CGPoint(x: 48.5, y: 3), control2: CGPoint(x: 53, y: -1.5))
            s.stroke(sprout, with: rim, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        }

        if growth == .teenSavant, bare {
            // A thin antenna with a star that twinkles now and then
            let a = swing(c, about: CGPoint(x: 50, y: 8), degrees: lag * 1.2 + sin(t * 1.3) * 4)
            a.stroke(line(CGPoint(x: 50, y: 8), CGPoint(x: 50, y: -2)), with: rim, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            let k = 1 + 0.25 * flick(t, period: 2.6, length: 0.5)
            a.fill(sparkle(50, -5, 1.15 * k), with: rim)
        }

        if growth.isAdult {
            // Three stars floating above his head, or above what he wears there
            let low = min(1, headTop(costume) - 5)
            let stars: [(x: CGFloat, dy: CGFloat, size: CGFloat)] = [(37, 0, 0.75), (50, -5, 1.1), (63, 0, 0.75)]
            for (i, star) in stars.enumerated() {
                let phase = CGFloat(i) * 1.1
                let bob = sin(t * 2 + phase) * 1.2
                let k = 1 + 0.2 * flick(t, period: 3, length: 0.45, offset: CGFloat(i) * 0.7)
                c.fill(sparkle(star.x + lag * 0.5, low + star.dy + bob, star.size * k), with: rim)
            }
        }
    }

    /// What grows on his face, in the space of `drawProps`: the savant's thin round glasses
    /// (on the eyes, like the glasses costume, which wins when worn) and the sportif's headband
    /// across the forehead. `glassesWorn`: the glasses costume is on, and wins. `width` is the body's width, which the headband wraps.
    static func drawGrowthFace(_ growth: YumiGrowth, glassesWorn: Bool, _ m: Moment, yaw: CGFloat, pitch: CGFloat,
                               eyesScale: CGFloat, width: CGFloat, in context: GraphicsContext) {
        let t = m.time
        var c = context
        c.concatenate(YumiFaceTurn.face(yaw: yaw, pitch: pitch))

        if growth.hasHeadband {
            var band = c
            band.translateBy(x: 50, y: 0)
            band.scaleBy(x: width, y: 1)
            band.translateBy(x: -50, y: 0)
            let red = rgb(0xFF5D6C)
            var arc = Path()
            arc.move(to: CGPoint(x: 12, y: 33))
            arc.addCurve(to: CGPoint(x: 88, y: 33), control1: CGPoint(x: 26, y: 19), control2: CGPoint(x: 74, y: 19))
            band.stroke(arc, with: .color(red), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            // The knot's two tails flutter and trail behind the lean
            for (i, end) in [CGPoint(x: 96, y: 28), CGPoint(x: 96, y: 36)].enumerated() {
                let tail = swing(band, about: CGPoint(x: 87, y: 32.5),
                                 degrees: sin(t * 5 + CGFloat(i) * 1.4) * 8 - m.lean * 0.4)
                tail.stroke(line(CGPoint(x: 87, y: 32.5), end), with: .color(red), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            }
        }

        if growth.hasGlasses, !glassesWorn {
            let frame = rgb(0xE8ECF8)
            for (i, sd) in [CGFloat(-1), 1].enumerated() {
                var lens = context
                lens.translateBy(x: 50, y: 45)
                lens.scaleBy(x: eyesScale, y: eyesScale)
                lens.translateBy(x: -50, y: -45)
                lens.concatenate(YumiFaceTurn.eye(sd, yaw: yaw, pitch: pitch))
                lens.opacity = 0.85
                lens.stroke(circle(0, 0, 11.5), with: .color(frame), lineWidth: 1.6)
                glint(circle(0, 0, 10.5), in: lens, t: t, period: 5.2, offset: CGFloat(i) * 0.12, alpha: 0.4)
            }
            var bridge = Path()
            bridge.move(to: CGPoint(x: 48.5, y: 44))
            bridge.addQuadCurve(to: CGPoint(x: 51.5, y: 44), control: CGPoint(x: 50, y: 42.4))
            var b = c
            b.opacity = 0.85
            b.stroke(bridge, with: .color(frame), lineWidth: 1.6)
        }
    }

    /// The gourmand's two soft pink cheeks, in the space of the face (clipped to the body by
    /// the caller). They follow the face when the head turns, and the body's width.
    static func drawCheeks(yaw: CGFloat, pitch: CGFloat, width: CGFloat, in context: GraphicsContext) {
        var c = context
        c.concatenate(YumiFaceTurn.face(yaw: yaw, pitch: pitch))
        c.opacity = 0.5
        for x: CGFloat in [24, 76] {
            let cx = 50 + (x - 50) * width
            c.fill(Path(ellipseIn: CGRect(x: cx - 6, y: 54.8, width: 12, height: 6.4)), with: .color(rgb(0xF58AD9)))
        }
    }
}

extension YumiOutfit {
    /// Every piece lives a little (a pompom, a scarf's end, a pendant): he keeps drawing while
    /// he wears one. The rim alone does not move.
    var moves: Bool { head != nil || face != nil || neck != nil }
}
