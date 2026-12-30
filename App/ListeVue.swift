import SwiftUI

struct ListeVue: View {
    @Environment(Radar.self) private var radar
    @Environment(\.openURL) private var openURL
    @State private var sansNom = false
    @AppStorage("parType") private var parType = true

    var body: some View {
        let appareils = radar.ordre.compactMap { radar.appareils[$0] }
        let visibles = appareils.filter { sansNom || !$0.anonyme }
        let caches = appareils.filter(\.anonyme).count
        // Les appareils surveillés restent visibles même quand ils sont absents.
        let absents = radar.surveilles.values
            .filter { radar.appareils[$0.id] == nil }
            .sorted { $0.nom < $1.nom }

        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Qu’as-tu perdu ?")
                    .font(.titre(27, .title))
                    .foregroundStyle(Color.encre)
                    .accessibilityAddTraits(.isHeader)
                Text(parType ? "Le plus proche est en haut de chaque groupe." : "Le signal le plus fort est en haut.")
                    .font(.texte(16))
                    .foregroundStyle(Color.encreDouce)
                    .padding(.bottom, 8)
                Picker("Classement", selection: $parType) {
                    Text("Par type").tag(true)
                    Text("Par signal").tag(false)
                }
                .pickerStyle(.segmented)
                .padding(.bottom, 8)

                if let aide {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(aide.titre).font(.gras(20, .title3)).foregroundStyle(Color.encre)
                        Text(aide.detail).font(.texte(16)).foregroundStyle(Color.encreDouce)
                        if radar.etat == .refuse {
                            Button("Ouvrir Réglages") {
                                if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) }
                            }
                            .buttonStyle(BoutonCapsule(couleur: .encre))
                        }
                    }
                    .padding(.vertical, 40)
                }

                if parType {
                    ForEach(Famille.allCases) { f in
                        let groupe = visibles.filter { $0.famille == f }
                        if !groupe.isEmpty {
                            entete(f.titre, groupe.count)
                            ForEach(groupe) { bouton($0) }
                        }
                    }
                    if !absents.isEmpty { entete("Attendus", absents.count) }
                } else {
                    ForEach(visibles) { bouton($0) }
                }
                ForEach(absents) { s in
                    Button { radar.chercher(s.id) } label: {
                        Rangee(titre: s.nom, detail: "Absent, tu seras prévenu", score: nil,
                               perdu: true, surveille: true)
                    }
                    .buttonStyle(.plain)
                }

                if caches > 0 {
                    Button(sansNom ? "Masquer les appareils sans nom"
                           : "Afficher \(caches) appareil\(caches > 1 ? "s" : "") sans nom") {
                        sansNom.toggle()
                    }
                    .buttonStyle(BoutonCapsule(couleur: .encre))
                    .padding(.top, 8)
                }
                if !radar.surveilles.isEmpty {
                    Text("Garde l’app ouverte pour être prévenu à coup sûr. L’écran reste allumé.")
                        .font(.texte(14, .footnote))
                        .foregroundStyle(Color.encreDouce)
                        .padding(.top, 8)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.snappy, value: radar.ordre)
            .animation(.snappy, value: parType)
        }
        .background(Color.glace.ignoresSafeArea())
    }

    private func bouton(_ a: Appareil) -> some View {
        Button { radar.chercher(a.id) } label: {
            Rangee(titre: a.titre, detail: detail(a), score: a.mesures.score,
                   perdu: a.mesures.perdu(Date()), surveille: radar.surveilles[a.id] != nil)
        }
        .buttonStyle(.plain)
    }

    private func entete(_ titre: String, _ nombre: Int) -> some View {
        HStack(spacing: 6) {
            Text(titre).foregroundStyle(Color.encre)
            Text("\(nombre)").foregroundStyle(Color.encreDouce)
        }
        .font(.gras(16, .headline))
        .padding(.top, 12)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func detail(_ a: Appareil) -> String {
        if a.mesures.perdu(Date()) { return "Signal perdu" }
        return a.nom == nil ? "Ne donne pas son nom" : "À portée"
    }

    private var aide: (titre: String, detail: String)? {
        switch radar.etat {
        case .ecoute where radar.appareils.isEmpty:
            return ("J’écoute…", "Vérifie que l’appareil est allumé et que son Bluetooth est actif.")
        case .eteint:
            return ("Le Bluetooth est coupé", "Active-le dans Réglages. La recherche reprendra seule.")
        case .refuse:
            return ("Il manque l’accès au Bluetooth", "Active Bluetooth pour Localise them dans Réglages.")
        case .indisponible:
            return ("Pas de Bluetooth ici", "Cet appareil ne permet pas d’écouter le Bluetooth.")
        default:
            return nil
        }
    }
}

/// Une rangée est aussi une jauge : sa couleur avance avec le signal.
private struct Rangee: View {
    let titre: String
    let detail: String
    let score: Double?
    let perdu: Bool
    let surveille: Bool

    var body: some View {
        let teinte = perdu ? Color.brume : .temperature(score ?? 0)
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(titre).font(.gras(17)).foregroundStyle(perdu ? Color.encreDouce : .encre)
                Text(detail).font(.texte(14, .subheadline)).foregroundStyle(Color.encreDouce)
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            if surveille {
                Image(systemName: "bell.fill").foregroundStyle(teinte).accessibilityLabel("Alerte active")
            }
            if let score {
                Text("\(Int(score.rounded()))")
                    .font(.titre(21, .title3))
                    .foregroundStyle(teinte)
                    .accessibilityLabel("signal \(Int(score.rounded())) sur 100")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 66)
        .background(alignment: .leading) {
            GeometryReader { g in
                teinte.opacity(0.20)
                    .frame(width: g.size.width * (score ?? 0) / 100)
                    .animation(.easeOut(duration: 0.4), value: score)
            }
        }
        .background(.white.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
