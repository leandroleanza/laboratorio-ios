import SwiftUI

@main
struct LaboratorioApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    var body: some View {
        ZStack {
            Color(red: 0.11, green: 0.10, blue: 0.09).ignoresSafeArea()
            VStack(spacing: 8) {
                Text("LABORATORIO")
                    .font(.system(.headline, design: .monospaced))
                    .tracking(6)
                Text("versione 0.1 · la busta sta arrivando")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(Color(red: 0.95, green: 0.92, blue: 0.87))
        }
    }
}
