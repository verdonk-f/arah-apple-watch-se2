import SwiftUI

@main
struct ArahPhoneApp: App {
    private let routing = RoutingSession()

    var body: some Scene {
        WindowGroup {
            VStack(spacing: 16) {
                Image(systemName: "applewatch").font(.largeTitle)
                Text("Arah").font(.title.bold())
                Text("Buka Arah di Apple Watch untuk memilih tujuan. Pastikan iPhone terhubung ke internet dan jam.")
                Text("iPhone meneruskan pencarian, lokasi awal, dan tujuan ke Apple Maps untuk menghitung rute. Panduan tampil di jam.")
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .padding()
        }
    }
}
