import MapKit
import WatchConnectivity

struct Place: Codable {
    let name: String
    let address: String
    let latitude: Double
    let longitude: Double
}

struct RouteStep: Codable {
    struct Point: Codable {
        let x: Double
        let y: Double
    }
    let instruction: String
    let points: [Point]
}

enum RoutingRequest: Codable {
    case search(String)
    case directions(latitude: Double, longitude: Double, destination: Place, walking: Bool)
}

enum RoutingReply: Codable {
    case places([Place])
    case steps([RouteStep])
    case unavailable
}

final class RoutingSession: NSObject, WCSessionDelegate {
    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState,
                 error: Error?) {}

    #if os(watchOS)
    func send(_ request: RoutingRequest) async throws -> RoutingReply {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else {
            throw URLError(.notConnectedToInternet)
        }
        let data = try JSONEncoder().encode(request)
        let reply: Data = try await withCheckedThrowingContinuation { continuation in
            WCSession.default.sendMessageData(data, replyHandler: { response in
                continuation.resume(returning: response)
            }, errorHandler: { error in
                continuation.resume(throwing: error)
            })
        }
        try Task.checkCancellation()
        let decoded = try (reply as NSData).decompressed(using: .lzfse)
        return try JSONDecoder().decode(RoutingReply.self, from: decoded as Data)
    }
    #else
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    func session(_ session: WCSession, didReceiveMessageData data: Data,
                 replyHandler: @escaping (Data) -> Void) {
        Task {
            let reply: RoutingReply
            do {
                let request = try JSONDecoder().decode(RoutingRequest.self, from: data)
                reply = try await resolve(request)
            } catch {
                reply = .unavailable
            }
            do {
                let encoded = try JSONEncoder().encode(reply)
                replyHandler(try (encoded as NSData).compressed(using: .lzfse) as Data)
            } catch {
                replyHandler(Data())
            }
        }
    }

    @MainActor
    private func resolve(_ request: RoutingRequest) async throws -> RoutingReply {
        switch request {
        case .search(let query):
            let search = MKLocalSearch.Request()
            search.naturalLanguageQuery = query
            let response = try await MKLocalSearch(request: search).start()
            return .places(response.mapItems.prefix(6).map { item in
                let coordinate = item.placemark.coordinate
                return Place(name: item.name ?? "Tujuan", address: item.placemark.title ?? "",
                             latitude: coordinate.latitude, longitude: coordinate.longitude)
            })
        case let .directions(latitude, longitude, destination, walking):
            let directions = MKDirections.Request()
            directions.source = MKMapItem(placemark: MKPlacemark(coordinate:
                CLLocationCoordinate2D(latitude: latitude, longitude: longitude)))
            directions.destination = MKMapItem(placemark: MKPlacemark(coordinate:
                CLLocationCoordinate2D(latitude: destination.latitude, longitude: destination.longitude)))
            directions.transportType = walking ? .walking : .automobile
            let response = try await MKDirections(request: directions).calculate()
            guard let route = response.routes.first else { return .unavailable }
            return .steps(route.steps.map { step in
                let line = step.polyline
                let points = (0..<line.pointCount).map { index in
                    let point = line.points()[index]
                    return RouteStep.Point(x: point.x, y: point.y)
                }
                return RouteStep(instruction: step.instructions, points: points)
            })
        }
    }
    #endif
}
