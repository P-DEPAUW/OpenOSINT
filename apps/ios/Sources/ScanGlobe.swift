import SwiftUI

/// A purely visual globe. The scan beam is tied to the real request state;
/// no decorative dots are represented as findings or geographic results.
struct ScanGlobe: View {
    let searching: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let coastlines: [[[Double]]] = {
        guard let url = Bundle.main.url(forResource: "land", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let rings = try? JSONDecoder().decode([[[Double]]].self, from: data) else { return [] }
        return rings
    }()
    private let blue = Color(red: 0.28, green: 0.76, blue: 0.98)
    private let violet = Color(red: 0.46, green: 0.35, blue: 0.92)

    var body: some View {
        VStack(spacing: 5) {
            TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduceMotion)) { timeline in
                let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, size in
                    draw(context, size: size, time: t)
                }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxHeight: 290)
                .accessibilityHidden(true)
            }
            Label(searching ? "Bronnen raadplegen…" : "Wereldwijde bronnen",
                  systemImage: searching ? "scope" : "globe.europe.africa")
                .font(.headline.weight(.semibold))
                .foregroundStyle(searching ? Color(red: 0.62, green: 0.88, blue: 0.98) : Color(red: 0.76, green: 0.81, blue: 0.87))
                .accessibilityIdentifier(searching ? "scanActive" : "scanIdle")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.black)
        .accessibilityElement(children: .contain)
    }

    private func draw(_ ctx: GraphicsContext, size: CGSize, time: Double) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let r = min(size.width, size.height) * 0.38
        let outer = r * 1.24
        let rotation = (time.truncatingRemainder(dividingBy: 95) / 95) * 2 * Double.pi + 0.20
        let tilt = 0.25
        func circle(_ radius: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: c.x-radius, y: c.y-radius, width: radius*2, height: radius*2))
        }
        func project(_ lon: Double, _ lat: Double) -> (CGPoint, Double) {
            let a = lon * .pi / 180 - rotation
            let b = lat * .pi / 180
            let x = cos(b) * sin(a)
            let y = sin(b) * cos(tilt) - cos(b) * cos(a) * sin(tilt)
            let z = sin(b) * sin(tilt) + cos(b) * cos(a) * cos(tilt)
            return (CGPoint(x: c.x + r*x, y: c.y - r*y), z)
        }
        func line(_ points: [[Double]]) -> Path {
            var p = Path()
            var visible = false
            for point in points where point.count >= 2 {
                let (q, z) = project(point[0], point[1])
                if z >= 0 {
                    if visible { p.addLine(to: q) } else { p.move(to: q) }
                    visible = true
                } else { visible = false }
            }
            return p
        }

        ctx.fill(circle(r), with: .radialGradient(
            Gradient(colors: [Color(red: 0.025, green: 0.075, blue: 0.14), .black]),
            center: c, startRadius: 0, endRadius: r))
        var grid = Path()
        for lat in stride(from: -75, through: 75, by: 15) {
            grid.addPath(line(stride(from: -180, through: 180, by: 3).map { [Double($0), Double(lat)] }))
        }
        for lon in stride(from: -180, to: 180, by: 15) {
            grid.addPath(line(stride(from: -90, through: 90, by: 3).map { [Double(lon), Double($0)] }))
        }
        ctx.stroke(grid, with: .color(blue.opacity(0.25)), lineWidth: 0.55)
        var land = Path()
        for ring in Self.coastlines { land.addPath(line(ring)) }
        ctx.drawLayer { layer in
            layer.addFilter(.blur(radius: 2.2))
            layer.stroke(land, with: .color(blue.opacity(0.75)), lineWidth: 2.2)
        }
        ctx.stroke(land, with: .color(blue.opacity(0.95)), lineWidth: 1.05)
        // Decorative graticule nodes, not geographic findings.
        for lat in stride(from: -60, through: 60, by: 30) {
            for lon in stride(from: -180, to: 180, by: 30) {
                let (point, z) = project(Double(lon), Double(lat))
                guard z > 0.12 else { continue }
                let d: CGFloat = 1.8
                ctx.fill(Path(ellipseIn: CGRect(x: point.x-d/2, y: point.y-d/2, width:d, height:d)), with: .color(blue.opacity(0.75)))
            }
        }
        ctx.stroke(circle(r), with: .color(blue.opacity(0.9)), lineWidth: 1.3)
        ctx.stroke(circle(outer), with: .color(blue.opacity(0.35)), lineWidth: 0.7)
        ctx.stroke(circle(outer*0.93), with: .color(blue.opacity(0.20)), lineWidth: 0.6)
        for i in 0..<72 {
            let a = Double(i) * .pi / 36
            let inner = outer * (i % 6 == 0 ? 0.91 : 0.965)
            var tick = Path()
            tick.move(to: CGPoint(x:c.x+inner*cos(a), y:c.y+inner*sin(a)))
            tick.addLine(to: CGPoint(x:c.x+outer*cos(a), y:c.y+outer*sin(a)))
            ctx.stroke(tick, with:.color(blue.opacity(i % 6 == 0 ? 0.85 : 0.35)), lineWidth: 0.8)
        }
        for (start, end, color) in [(200.0, 248.0, blue), (25.0, 72.0, violet)] {
            var arc = Path()
            arc.addArc(center:c,radius:outer*1.025,startAngle:.degrees(start),endAngle:.degrees(end),clockwise:false)
            ctx.stroke(arc,with:.color(color.opacity(0.8)),style:StrokeStyle(lineWidth:2.5,lineCap:.round))
        }
        if searching {
            let a = time.truncatingRemainder(dividingBy: 3.8) / 3.8 * 2 * Double.pi - .pi/2
            for i in 0..<24 {
                let end = a - Double(i)*0.025
                var sector = Path()
                sector.move(to:c)
                sector.addArc(center:c,radius:r,startAngle:.radians(end-0.027),endAngle:.radians(end),clockwise:false)
                sector.closeSubpath()
                ctx.fill(sector,with:.color(blue.opacity(0.42*(1-Double(i)/24))))
            }
            var beam = Path()
            beam.move(to:c)
            beam.addLine(to:CGPoint(x:c.x+r*cos(a),y:c.y+r*sin(a)))
            ctx.stroke(beam,with:.color(blue),lineWidth:2.1)
            // The central eye appears only while the real lookup is running.
            let w = r * 0.38, h = r * 0.16
            var eye = Path()
            eye.move(to: CGPoint(x:c.x-w,y:c.y))
            eye.addQuadCurve(to: CGPoint(x:c.x+w,y:c.y), control: CGPoint(x:c.x,y:c.y-h*2))
            eye.addQuadCurve(to: CGPoint(x:c.x-w,y:c.y), control: CGPoint(x:c.x,y:c.y+h*2))
            eye.closeSubpath()
            ctx.fill(eye, with: .color(.black.opacity(0.75)))
            ctx.stroke(eye, with: .color(blue), lineWidth: 1.3)
            ctx.stroke(circle(h*0.85), with: .color(blue), lineWidth: 1.6)
            ctx.stroke(circle(h*0.55), with: .color(violet.opacity(0.9)), lineWidth: 0.8)
            ctx.fill(circle(h*0.26),with:.color(blue.opacity(0.9)))
        }
    }
}
