import MapKit

struct Cue {
    let offset: Double
    let text: String

    var symbol: String {
        let words = text.lowercased()
        if words.contains("putar balik") || words.contains("u-turn") { return "arrow.uturn.backward" }
        if words.contains("kiri") || words.contains("left") { return "arrow.turn.up.left" }
        if words.contains("kanan") || words.contains("right") { return "arrow.turn.up.right" }
        return "location.north.fill"
    }
}

struct Route {
    let points: [MKMapPoint]
    let offsets: [Double]
    let cues: [Cue]
    let name: String
    let isDemo: Bool
    var length: Double { offsets.last ?? 0 }

    init(_ route: MKRoute, name: String) throws {
        var path = [MKMapPoint]()
        var distances = [Double]()
        var turns = [Cue]()
        var total = 0.0
        for step in route.steps {
            let line = step.polyline
            guard line.pointCount > 1 else { continue }
            // Each instruction applies at the beginning of its step.
            if !step.instructions.isEmpty {
                turns.append(Cue(offset: total, text: step.instructions))
            }
            for i in 0..<line.pointCount {
                let point = line.points()[i]
                if let last = path.last {
                    let distance = point.distance(to: last)
                    if distance < 0.1 { continue }
                    total += distance
                }
                path.append(point)
                distances.append(total)
            }
        }
        guard total > 0 else { throw URLError(.cannotParseResponse) }
        points = path
        offsets = distances
        cues = turns
        self.name = name
        isDemo = false
    }

    static let demo = Route()

    private init() {
        let start = MKMapPoint(CLLocationCoordinate2D(latitude: -6.175, longitude: 106.827))
        let unit = MKMapPointsPerMeterAtLatitude(start.coordinate.latitude)
        points = [start, MKMapPoint(x: start.x, y: start.y - 120 * unit),
                  MKMapPoint(x: start.x - 80 * unit, y: start.y - 120 * unit),
                  MKMapPoint(x: start.x - 80 * unit, y: start.y - 180 * unit)]
        offsets = [0, 120, 200, 260]
        cues = [Cue(offset: 120, text: "Belok kiri"), Cue(offset: 200, text: "Belok kanan")]
        name = "Demo"
        isDemo = true
    }

    // Project onto road segments, not the straight line to the next junction.
    func match(_ position: MKMapPoint, previous: Double) -> (offset: Double, error: Double) {
        var best = (offset: previous, error: Double.infinity)
        var score = Double.infinity
        for i in 1..<points.count {
            let a = points[i - 1], b = points[i]
            let dx = b.x - a.x, dy = b.y - a.y
            let ratio = ((position.x - a.x) * dx + (position.y - a.y) * dy) / (dx * dx + dy * dy)
            let t = min(1, max(0, ratio))
            let error = position.distance(to: MKMapPoint(x: a.x + dx * t, y: a.y + dy * t))
            let offset = offsets[i - 1] + t * (offsets[i] - offsets[i - 1])
            let cost = error + min(20, abs(offset - previous) * 0.05)
            if cost < score {
                score = cost
                best = (offset, error)
            }
        }
        return best
    }
}

struct ProgressState {
    let route: Route
    var offset = 0.0
    var offRoute = false
    var position: MKMapPoint
    var arrived: Bool {
        !offRoute && route.length - offset < 12 && position.distance(to: route.points.last!) < 18
    }
    var next: Cue {
        route.cues.first { $0.offset > offset + 2 }
            ?? Cue(offset: route.length, text: "Menuju tujuan")
    }

    init(route: Route) {
        self.route = route
        position = route.points[0]
    }

    mutating func update(_ point: MKMapPoint) {
        position = point
        let match = route.match(point, previous: offset)
        offRoute = match.error > 40
        if !offRoute { offset = match.offset }
    }
}
