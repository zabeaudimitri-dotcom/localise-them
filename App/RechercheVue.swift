import SwiftUI

struct RechercheVue: View {
    let id: UUID
    @Environment(Radar.self) private var radar
    @Environment(\.accessibilityReduceMotion) private var calme
    @State private var choix = false
    @State private var refus = false

    var body: some View {
        // Redessine en continu : ondes, courbe et compteur dépendent de l'heure.
        TimelineView(.animation) { temps in
            contenu(temps.date)
        }
        .confirmationDialog("Me prévenir", isPresented: $choix, titleVisibility: .visible) {
            Button("Dès qu’il est détecté") { activer(.detecte) }
            Button("Quand il est tout près") { activer(.toutPres) }
            if radar.surveilles[id] != nil {
                Button("Ne plus me prévenir", role: .destructive) { radar.oublier(id) }
            }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text(radar.appareils[id]?.nom == nil
                 ? "Cet appareil change souvent d’identifiant : l’alerte peut ne pas marcher."
                 : "Une notification par arrivée, après au moins 5 minutes d’absence.")
        }
        .alert("Notifications désactivées", isPresented: $refus) {
            Button("OK") {}
        } message: {
            Text("Active-les pour Localiser like dans Réglages, sinon l’alerte restera muette.")
        }
    }

    private func activer(_ d: Declencheur) {
        Task { refus = !(await radar.surveiller(id, d)) }
    }

    private func contenu(_ date: Date) -> some View {
        let a = radar.appareils[id]
        let m = a?.mesures ?? Mesures()
        let perdu = m.perdu(date)
        let score = m.score

        return GeometryReader { g in
            let rayon = min(g.size.width * 0.36, g.size.height * 0.21)
            ZStack {
                Courbe(points: m.trace, date: date)
                    .frame(height: g.size.height * 0.15)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)

                VStack(spacing: 0) {
                    HStack {
                        Button("Retour") { radar.revenir() }
                        Spacer()
                        Button(radar.muet ? "Remettre le son" : "Couper le son") { radar.muet.toggle() }
                    }
                    .buttonStyle(BoutonCapsule(couleur: .white))

                    Text(a?.titre ?? "")
                        .font(.gras(20, .title3))
                        .lineLimit(1)
                        .padding(.top, 28)

                    ZStack {
                        if !calme && !perdu { onde(date, rayon) }
                        Circle().fill(.white.opacity(0.10)).frame(width: rayon * 2, height: rayon * 2)
                        Text(perdu ? "?" : "\(Int(score.rounded()))")
                            .font(.chiffre(score >= 99.5 && !perdu ? rayon * 0.64 : rayon * 0.84))
                            .monospacedDigit()
                    }
                    .frame(width: rayon * 2, height: rayon * 2)
                    .padding(.vertical, 24)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(perdu ? "Signal perdu" : "Signal \(Int(score.rounded())) sur 100")

                    Text(perdu ? "Signal perdu" : mot(score: score)).font(.titre(28, .title))
                    Text(conseil(m, perdu, date))
                        .font(.texte(17))
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)

                    Button { choix = true } label: {
                        Label(libelleAlerte, systemImage: radar.surveilles[id] == nil ? "bell" : "bell.fill")
                    }
                    .buttonStyle(BoutonCapsule(couleur: .white))
                    .padding(.top, 22)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
            }
            .foregroundStyle(.white)
        }
        .background {
            (perdu ? Color.brume : .temperature(score))
                .animation(.easeOut(duration: 0.4), value: score)
                .animation(.easeOut(duration: 0.6), value: perdu)
                .ignoresSafeArea()
        }
    }

    /// Chaque bip lance une onde : on voit le rythme même sans le son.
    @ViewBuilder
    private func onde(_ date: Date, _ rayon: CGFloat) -> some View {
        if let bip = radar.dernierBip {
            let k = min(1, max(0, date.timeIntervalSince(bip) / 1.2))
            Circle()
                .fill(.white.opacity(0.14 * (1 - k)))
                .frame(width: rayon * 2, height: rayon * 2)
                .scaleEffect(1 + 1.5 * (1 - pow(1 - k, 3)))
        }
    }

    private var libelleAlerte: String {
        switch radar.surveilles[id]?.declencheur {
        case nil: return "Me prévenir"
        case .detecte: return "Alerte à la détection"
        case .toutPres: return "Alerte tout près"
        }
    }

    private func conseil(_ m: Mesures, _ perdu: Bool, _ date: Date) -> String {
        if perdu {
            guard m.vu != nil else { return "Pas encore entendu. Déplace-toi." }
            return "Rien depuis \(Int(m.age(date))) s. Reviens sur tes pas."
        }
        switch m.tendance(date) {
        case .approche: return "Tu te rapproches, continue."
        case .eloigne: return "Tu t’éloignes, fais demi-tour."
        case .stable: return m.score >= 85 ? "Regarde juste autour de toi." : "Avance lentement dans une direction."
        }
    }
}

/// Les 30 dernières secondes, en relief au bas de l'écran.
private struct Courbe: View {
    let points: [Mesures.Point]
    let date: Date

    var body: some View {
        Canvas { ctx, taille in
            let p = points.map { q in
                CGPoint(x: taille.width * (1 - date.timeIntervalSince(q.date) / dureeTrace),
                        y: (taille.height - 12) * (1 - q.score / 100) + 2)
            }
            guard let premier = p.first, let dernier = p.last, p.count > 1 else { return }
            var ligne = Path()
            ligne.addLines(p)
            var relief = ligne
            relief.addLine(to: CGPoint(x: dernier.x, y: taille.height))
            relief.addLine(to: CGPoint(x: premier.x, y: taille.height))
            relief.closeSubpath()
            ctx.fill(relief, with: .color(.white.opacity(0.14)))
            ctx.stroke(ligne, with: .color(.white.opacity(0.75)), lineWidth: 2)
        }
    }
}
