import Foundation

/// Sans nouvelle mesure au-delà : signal perdu, plus de bip.
public let delaiPerdu: TimeInterval = 8
/// Sans nouvelle mesure au-delà : l'appareil quitte la liste.
public let delaiOubli: TimeInterval = 30
/// Durée de la courbe d'historique.
public let dureeTrace: TimeInterval = 30

/// dBm vers 0 (très loin) à 100 (collé).
public func echelle(dbm: Double) -> Double {
    min(100, max(0, (dbm + 100) * 100 / 65))
}

/// 1,5 s très loin, 0,12 s tout près.
public func intervalleBip(score: Double) -> TimeInterval {
    1.5 * pow(0.12 / 1.5, score / 100)
}

public func mot(score: Double) -> String {
    switch score {
    case 85...: return "Brûlant"
    case 65...: return "Chaud"
    case 45...: return "Tiède"
    case 22...: return "Froid"
    default: return "Glacial"
    }
}

/// Devine le type d'appareil d'après les données du fabricant (2 octets d'identifiant, puis le contenu).
public func deviner(fabricant: Data?) -> String? {
    guard let d = fabricant.map({ [UInt8]($0) }), d.count >= 2 else { return nil }
    switch UInt16(d[0]) | UInt16(d[1]) << 8 {
    case 0x004C:
        switch d.count > 2 ? d[2] : 0 {
        case 0x07: return "AirPods ou Beats, sans doute"
        case 0x10, 0x0C: return "iPhone, iPad, Mac ou Watch"
        case 0x12: return "Objet du réseau Localiser"
        default: return "Appareil Apple"
        }
    case 0x0075: return "Appareil Samsung"
    default: return nil
    }
}

public enum Tendance: Equatable { case approche, eloigne, stable }

/// Un appareil entendu, avec son signal lissé.
public struct Mesures {
    public struct Point {
        public let date: Date
        public let score: Double
    }

    private var brut: [Double] = []
    private var lisse: Double?
    public private(set) var vu: Date?
    public private(set) var trace: [Point] = []

    public init() {}

    public var score: Double { lisse.map { echelle(dbm: $0) } ?? 0 }

    /// Renvoie `false` si la mesure est absente (127 et 0) ou aberrante.
    @discardableResult
    public mutating func ajouter(rssi: Int, a date: Date) -> Bool {
        guard (-110..<0).contains(rssi) else { return false }
        if let vu, date.timeIntervalSince(vu) > delaiPerdu {
            brut = []
            lisse = nil
        }
        brut.append(Double(rssi))
        if brut.count > 5 { brut.removeFirst() }
        // La médiane écarte les pics parasites, le lissage calme l'affichage.
        let mediane = brut.sorted()[brut.count / 2]
        lisse = lisse.map { $0 + 0.4 * (mediane - $0) } ?? mediane
        vu = date
        trace.append(Point(date: date, score: score))
        trace.removeAll { date.timeIntervalSince($0.date) > dureeTrace }
        return true
    }

    public func age(_ date: Date) -> TimeInterval {
        vu.map { date.timeIntervalSince($0) } ?? .infinity
    }

    public func perdu(_ date: Date) -> Bool { age(date) > delaiPerdu }

    /// Compare les 2 dernières secondes aux 4 précédentes.
    public func tendance(_ date: Date) -> Tendance {
        func moyenne(_ de: TimeInterval, _ a: TimeInterval) -> Double? {
            let v = trace.filter {
                let age = date.timeIntervalSince($0.date)
                return age >= de && age < a
            }.map(\.score)
            return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
        }
        guard let recent = moyenne(0, 2), let avant = moyenne(2, 6) else { return .stable }
        if recent - avant > 4 { return .approche }
        if avant - recent > 4 { return .eloigne }
        return .stable
    }
}
