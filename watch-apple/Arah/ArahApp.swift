import SwiftUI
import MapKit
import Combine

@main
struct ArahApp: App {
    @StateObject private var nav = Navigator()

    var body: some Scene {
        WindowGroup {
            if let trip = nav.trip {
                Guidance(nav: nav, state: trip)
            } else {
                Destinations(nav: nav)
            }
        }
    }
}

struct Destinations: View {
    @ObservedObject var nav: Navigator
    @State private var query = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if nav.busy {
                    ProgressView()
                    Text(nav.message)
                    Button("Batal") { nav.stop() }
                } else {
                    TextField("Tujuan dan kota", text: $query)
                        .onChange(of: query) { _, _ in nav.results = []; nav.message = "" }
                    HStack {
                        Button("Cari") { nav.search(query) }
                            .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        Button("Demo") { nav.demo() }.tint(.teal)
                            .accessibilityIdentifier("demo")
                    }
                    if !nav.message.isEmpty { Text(nav.message).font(.footnote) }
                    Button {
                        nav.walking.toggle()
                    } label: {
                        Label(nav.walking ? "Jalan kaki" : "Mobil",
                              systemImage: nav.walking ? "figure.walk" : "car.fill")
                    }
                    .accessibilityIdentifier("mode")
                    ForEach(nav.results.indices, id: \.self) { index in
                        let item = nav.results[index]
                        Button { nav.start(item) } label: {
                            VStack(alignment: .leading) {
                                Text(item.name ?? "Tujuan").bold()
                                Text(item.placemark.title ?? "").font(.caption2)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct Guidance: View {
    @ObservedObject var nav: Navigator
    let state: ProgressState
    @State private var showStreets = false
    private let clock = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    private var instruction: String {
        if !nav.message.isEmpty { return nav.message }
        if state.offRoute { return "Di luar rute" }
        if state.arrived { return "Sudah tiba" }
        return state.next.text
    }

    private var symbol: String {
        if !nav.message.isEmpty || state.offRoute { return "exclamationmark.triangle.fill" }
        if state.arrived || state.next.offset == state.route.length { return "flag.checkered" }
        return state.next.symbol
    }

    private func distance(_ meters: Double) -> String {
        meters >= 1000 ? String(format: "%.1f km", meters / 1000) : "\(Int(meters.rounded())) m"
    }

    var body: some View {
        TabView {
            ScrollView {
                VStack(spacing: 4) {
                    HStack {
                        if state.route.isDemo { Text("DEMO").font(.caption2) }
                        Image(systemName: symbol)
                        if !state.offRoute && !state.arrived && nav.message.isEmpty {
                            Text(distance(state.next.offset - state.offset)).monospacedDigit()
                        }
                    }.font(.title3.bold()).foregroundStyle(.mint)
                    Text(instruction).font(.headline).multilineTextAlignment(.center)
                        .accessibilityIdentifier("cue")
                    if state.route.isDemo && !state.arrived {
                        Button("Lanjut") { nav.nextDemoPoint() }.tint(.teal)
                            .accessibilityIdentifier("next")
                    }
                    if nav.busy {
                        Button("Batal") { nav.cancelReroute() }
                    } else if state.offRoute {
                        Button("Rute ulang") { nav.reroute() }
                    }
                    Button(state.arrived ? "Selesai" : "Berhenti") { nav.stop() }
                        .tint(.red).accessibilityIdentifier("stop")
                    Text(state.route.name).font(.caption2)
                    if !state.arrived && !state.offRoute && nav.message.isEmpty {
                        Text("Sisa \(distance(state.route.length - state.offset))").font(.caption2)
                    }
                }
            }
            VStack(spacing: 2) {
                if showStreets {
                    StreetMap(state: state)
                } else {
                    RouteSketch(state: state)
                }
                Button(showStreets ? "Garis rute" : "Peta jalan") { showStreets.toggle() }
                    .font(.caption)
            }
        }
        .tabViewStyle(.page)
        .onReceive(clock) { _ in nav.checkSignal() }
    }
}

struct StreetMap: View {
    let state: ProgressState
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        Map(position: $camera) {
            MapPolyline(coordinates: state.route.points.map(\.coordinate))
                .stroke(.cyan, lineWidth: 4)
            Marker("Posisi", systemImage: "location.fill", coordinate: state.position.coordinate)
                .tint(.green)
        }
        .onChange(of: [state.position.x, state.position.y], initial: true) { _, _ in
            camera = .region(MKCoordinateRegion(center: state.position.coordinate,
                                                latitudinalMeters: 450, longitudinalMeters: 450))
        }
    }
}

struct RouteSketch: View {
    let state: ProgressState

    var body: some View {
        Canvas { context, size in
            let points = state.route.points
            let scale = Double(min(size.width, size.height)) / 500
                / MKMapPointsPerMeterAtLatitude(state.position.coordinate.latitude)
            func screen(_ p: MKMapPoint) -> CGPoint {
                CGPoint(x: size.width / 2 + CGFloat((p.x - state.position.x) * scale),
                        y: size.height / 2 + CGFloat((p.y - state.position.y) * scale))
            }
            var path = Path()
            path.addLines(points.map(screen))
            context.stroke(path, with: .color(.cyan), lineWidth: 4)
            let center = screen(state.position)
            let dot = CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10)
            context.fill(Path(ellipseIn: dot), with: .color(.green))
        }
        .clipped()
        .accessibilityLabel("Sketsa rute, utara di atas")
    }
}
