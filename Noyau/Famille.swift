import Foundation

/// Les groupes de la liste, dans leur ordre d'affichage.
public enum Famille: Int, CaseIterable, Identifiable {
    case audio, ordinateurs, sante, maison, saisie, balises, autres

    public var id: Int { rawValue }

    public var titre: String {
        switch self {
        case .audio: return "Audio"
        case .ordinateurs: return "Téléphones et ordinateurs"
        case .sante: return "Montres et santé"
        case .maison: return "TV et maison"
        case .saisie: return "Claviers, souris et manettes"
        case .balises: return "Balises"
        case .autres: return "Autres"
        }
    }

    /// Le premier groupe trouvé gagne : « Galaxy Buds » est de l'audio avant d'être un Galaxy.
    /// Une espace dans le mot-clé marque un début ou une fin de mot.
    private static let motsCles: [(Famille, [String])] = [
        (.saisie, ["clavier", "keyboard", "souris", "mouse", "trackpad", " mx ", "manette", "controller",
                   "gamepad", "dualsense", "dualshock", "joy con", "pencil", "stylet"]),
        (.audio, ["airpod", "buds", "beats", "casque", "ecouteur", "enceinte", "headphone", "headset", "earphone",
                  "speaker", "soundbar", "barre de son", "soundcore", "homepod", "sonos", "sennheiser", "marshall",
                  "jabra", "1000xm", " jbl ", " bose ", " audio "]),
        (.sante, ["watch", "montre", " band ", "garmin", "forerunner", "fitbit", "amazfit", "withings", " polar ",
                  " oura", "tensiometre", "cardio", "balance", " scale", "toothbrush", "oral b", "brosse a dents"]),
        (.balises, ["airtag", "smarttag", " tag ", " tile ", "chipolo", "tracker", "balise", "beacon"]),
        (.maison, [" tv ", "smarttv", "televis", "chromecast", "bravia", " roku", "freebox", "livebox", " echo ",
                   " alexa", "ampoule", "lampe", " lamp ", " bulb", " hue ", " led ", "thermo", "netatmo", " nest ",
                   "imprimante", "printer", "laserjet", "officejet", "deskjet", "epson", "aspirateur", "vacuum",
                   "roomba", "deebot", "ecovacs", "dreame", "serrure", " nuki", " ikea ", "tradfri", "switchbot",
                   "govee", "projecteur", "projector"]),
        (.ordinateurs, ["iphone", "ipad", "macbook", "imac", " mac ", " pc ", "laptop", "desktop", "thinkpad",
                        " surface ", " dell ", " galaxy ", " pixel ", "huawei", "xiaomi", "redmi", "oneplus", " oppo ",
                        " honor ", " phone", "telephone", "smartphone", "ordinateur", "tablet"]),
    ]

    /// Services Bluetooth normalisés, et ceux que les fabricants de balises ont réservés.
    private static let services: [String: Famille] = [
        "1812": .saisie,
        "1844": .audio, "184E": .audio, "1850": .audio, "1853": .audio,
        "1808": .sante, "1809": .sante, "180D": .sante, "1810": .sante, "181D": .sante,
        "FEED": .balises, "FEEC": .balises, "FD5A": .balises, "FCB2": .balises, "FEAA": .balises,
    ]

    /// Le nom d'abord, puis les services, puis la supposition tirée du fabricant.
    public static func deviner(nom: String?, indice: String?, services: [String]) -> Famille {
        if let nom, let f = lire(nom) { return f }
        for s in services {
            if let f = Self.services[s.uppercased()] { return f }
        }
        guard let indice else { return .autres }
        if indice.hasPrefix("AirPods") { return .audio }
        if indice.hasPrefix("iPhone") { return .ordinateurs }
        if indice.hasPrefix("Objet du réseau") { return .balises }
        return .autres
    }

    private static func lire(_ texte: String) -> Famille? {
        let simple = texte.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
        let mots = simple.split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
        let cherche = " \(mots) "
        return motsCles.first { $0.1.contains { cherche.contains($0) } }?.0
    }
}
