import Foundation

public enum Declencheur: String, Codable {
    case detecte
    case toutPres
}

/// Un appareil surveillé. Décide quand notifier : une fois par arrivée,
/// puis plus rien tant qu'il n'est pas reparti depuis 5 minutes.
public struct Surveillance: Codable, Identifiable {
    public static let absence: TimeInterval = 5 * 60
    static let seuilPres = 65.0
    static let seuilLoin = 50.0

    public let id: UUID
    public var nom: String
    /// Vrai si `nom` vient de l'appareil et non d'une supposition.
    public var nomReel: Bool
    public var declencheur: Declencheur
    /// Services annoncés : iOS en a besoin pour écouter en arrière-plan.
    public var services: [String]
    /// Dernière fois où la condition était remplie.
    var derniereFois: Date?

    /// `present` : l'appareil est là au moment du réglage, ce n'est donc pas une arrivée.
    public init(id: UUID, nom: String, nomReel: Bool, declencheur: Declencheur,
                services: [String], score: Double, present: Bool, a date: Date) {
        self.id = id
        self.nom = nom
        self.nomReel = nomReel
        self.declencheur = declencheur
        self.services = services
        let remplie = present && (declencheur == .detecte || score >= Self.seuilPres)
        derniereFois = remplie ? date : nil
    }

    /// À appeler à chaque mesure. Renvoie `true` s'il faut notifier maintenant.
    public mutating func mesurer(score: Double, a date: Date) -> Bool {
        let recente = derniereFois.map { date.timeIntervalSince($0) < Self.absence } ?? false
        switch declencheur {
        case .detecte:
            derniereFois = date
            return !recente
        case .toutPres:
            if score >= Self.seuilPres {
                derniereFois = date
                return !recente
            }
            // Entre les deux seuils, un appareil déjà signalé compte encore comme présent.
            if recente && score >= Self.seuilLoin { derniereFois = date }
            return false
        }
    }
}

extension Surveillance {
    /// La même surveillance, pour un appareil qui a changé d'identifiant.
    public func avecIdentifiant(_ nouveau: UUID) -> Surveillance {
        var s = Surveillance(id: nouveau, nom: nom, nomReel: nomReel, declencheur: declencheur,
                             services: services, score: 0, present: false, a: .distantPast)
        s.derniereFois = derniereFois
        return s
    }
}
