import SwiftUI

@main
struct LocaliserLikeApp: App {
    @State private var radar = Radar(demo: CommandLine.arguments.contains("--demo"))
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Accueil()
                .environment(radar)
                .preferredColorScheme(.light)
        }
        .onChange(of: phase) { _, nouvelle in
            radar.changerPhase(actif: nouvelle != .background)
        }
    }
}

struct Accueil: View {
    @Environment(Radar.self) private var radar

    var body: some View {
        if let id = radar.cible {
            RechercheVue(id: id)
        } else {
            ListeVue()
        }
    }
}
