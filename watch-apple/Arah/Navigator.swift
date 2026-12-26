import MapKit
import SwiftUI
import WatchKit

@MainActor
final class Navigator: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    @Published var results: [Place] = []
    @Published var busy = false
    @Published var message = ""
    @Published var trip: ProgressState?
    @Published var walking = true

    private let gps = CLLocationManager()
    private let routing = RoutingSession()
    private var destination: Place?
    private var operation: Task<Void, Never>?
    private var lastAlert = ""
    private var lastFix: Date?

    override init() {
        super.init()
        gps.delegate = self
        gps.desiredAccuracy = kCLLocationAccuracyBest
        gps.distanceFilter = kCLDistanceFilterNone
    }

    func search(_ query: String) {
        results = []
        message = ""
        busy = true
        operation = Task {
            defer { if !Task.isCancelled { busy = false } }
            do {
                guard case let .places(places) = try await routing.send(.search(query)) else {
                    throw URLError(.badServerResponse)
                }
                try Task.checkCancellation()
                results = places
                if results.isEmpty { message = "Tujuan tidak ditemukan." }
            } catch {
                if !Task.isCancelled { message = "Buka Arah di iPhone dan cek koneksi internet." }
            }
        }
    }

    func start(_ item: Place) {
        operation = nil
        destination = item
        busy = true
        message = "Mencari lokasi…"
        requestFix()
    }

    private func requestFix() {
        switch gps.authorizationStatus {
        case .notDetermined: gps.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse: gps.requestLocation()
        default: failLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard destination != nil else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            if trip != nil { manager.startUpdatingLocation() }
            else if busy && operation == nil { manager.requestLocation() }
        case .denied, .restricted: failLocation()
        default: break
        }
    }

    private func failLocation() {
        stop()
        message = "Lokasi tidak tersedia. Periksa izin GPS dan coba lagi."
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if trip != nil { message = "Sinyal GPS hilang" }
        else if busy && destination != nil { failLocation() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let item = destination, let fix = locations.last else { return }
        guard trip != nil || operation == nil else { return }
        guard (0...35).contains(fix.horizontalAccuracy), abs(fix.timestamp.timeIntervalSinceNow) < 20 else {
            if trip == nil { failLocation() }
            else { message = "GPS kurang akurat" }
            return
        }
        lastFix = fix.timestamp
        if trip != nil {
            if !busy { message = "" }
            advance(MKMapPoint(fix.coordinate))
            guard busy, operation == nil else { return }
        }

        let request = RoutingRequest.directions(latitude: fix.coordinate.latitude,
                                                longitude: fix.coordinate.longitude,
                                                destination: item, walking: walking)
        message = "Menghitung rute…"
        operation = Task {
            do {
                guard case let .steps(steps) = try await routing.send(request) else {
                    throw URLError(.badServerResponse)
                }
                try Task.checkCancellation()
                let position = trip?.position ?? MKMapPoint(fix.coordinate)
                trip = ProgressState(route: try Route(steps, name: item.name))
                lastAlert = ""
                busy = false
                message = ""
                gps.startUpdatingLocation()
                advance(position)
            } catch {
                guard !Task.isCancelled else { return }
                if trip != nil {
                    cancelReroute()
                    message = "Rute ulang gagal. Rute lama tetap aktif."
                    return
                }
                stop()
                message = "Rute tidak tersedia. Coba mode lain atau cek koneksi."
            }
        }
    }

    func checkSignal() {
        if destination != nil, let lastFix, Date().timeIntervalSince(lastFix) > 25 {
            message = "Menunggu GPS…"
        }
    }

    private func advance(_ point: MKMapPoint) {
        guard var state = trip else { return }
        state.update(point)
        trip = state
        let distance = state.next.offset - state.offset
        let band = distance <= 45 ? 1 : distance <= 150 ? 2 : 3
        let key = state.offRoute ? "off" : state.arrived ? "end" : "\(state.next.offset)-\(band)"
        if key != lastAlert {
            lastAlert = key
            if state.offRoute { WKInterfaceDevice.current().play(.failure) }
            else if state.arrived { WKInterfaceDevice.current().play(.success) }
            else if band < 3 { WKInterfaceDevice.current().play(.notification) }
        }
        if state.arrived {
            if busy { cancelReroute() }
            gps.stopUpdatingLocation()
            destination = nil
        }
    }

    func reroute() {
        guard destination != nil, trip != nil, !busy else { return }
        // Keep the current route and wait for the next accurate GPS fix.
        operation = nil
        busy = true
        message = "Mencari lokasi…"
    }

    func cancelReroute() {
        operation?.cancel()
        operation = nil
        busy = false
        message = ""
    }

    func demo() {
        stop()
        trip = ProgressState(route: .demo)
    }

    func nextDemoPoint() {
        guard let state = trip, state.route.isDemo,
              let i = state.route.offsets.firstIndex(where: { $0 > state.offset + 2 }) else { return }
        advance(state.route.points[i])
    }

    func stop() {
        gps.stopUpdatingLocation()
        operation?.cancel()
        operation = nil
        trip = nil
        destination = nil
        busy = false
        message = ""
        lastAlert = ""
        lastFix = nil
    }
}
