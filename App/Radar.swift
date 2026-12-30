import CoreBluetooth
import Observation
import SwiftUI
import UIKit

struct Appareil: Identifiable {
    let id: UUID
    var nom: String?
    var indice: String?
    var services: [String] = []
    var mesures = Mesures()
    /// Gardée en mémoire : la liste se redessine souvent.
    private(set) var famille = Famille.autres

    var titre: String { nom ?? indice ?? "Appareil sans nom" }
    var anonyme: Bool { nom == nil && indice == nil }

    mutating func classer() {
        famille = .deviner(nom: nom, indice: indice, services: services)
    }
}

enum EtatRadio {
    case demarrage, ecoute, eteint, refuse, indisponible
}

/// Écoute Bluetooth, appareils entendus, bips et surveillance. Tout se passe sur le fil principal.
@MainActor
@Observable
final class Radar: NSObject {
    private(set) var appareils: [UUID: Appareil] = [:]
    private(set) var ordre: [UUID] = []
    private(set) var etat: EtatRadio = .demarrage
    private(set) var surveilles: [UUID: Surveillance] = [:]
    private(set) var dernierBip: Date?
    private(set) var cible: UUID?
    var muet = false

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private let bip = Bip()
    @ObservationIgnored private let notifications = Notifications()
    @ObservationIgnored private var horloge: Timer?
    @ObservationIgnored private var dernierTri = Date.distantPast
    @ObservationIgnored private var derniereSauvegarde = Date.distantPast
    @ObservationIgnored private var actif = true
    @ObservationIgnored private let debutDemo: Date?

    private static let cle = "surveilles"

    init(demo: Bool) {
        debutDemo = demo ? Date() : nil
        super.init()
        if !demo {
            charger()
            central = CBCentralManager(delegate: self, queue: .main)
        } else {
            etat = .ecoute
        }
        let h = Timer(timeInterval: 0.02, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.battre() }
        }
        RunLoop.main.add(h, forMode: .common)
        horloge = h
        ajusterEcran()
    }

    // MARK: - Actions

    func chercher(_ id: UUID) {
        if appareils[id] == nil, let s = surveilles[id] {
            var a = Appareil(id: id, nom: s.nomReel ? s.nom : nil, indice: s.nomReel ? nil : s.nom,
                             services: s.services)
            a.classer()
            appareils[id] = a
        }
        cible = id
        dernierBip = nil
        bip.preparer()
        ajusterEcran()
    }

    func revenir() {
        cible = nil
        ajusterEcran()
    }

    /// Renvoie `false` si les notifications sont refusées dans Réglages.
    func surveiller(_ id: UUID, _ declencheur: Declencheur) async -> Bool {
        guard let a = appareils[id] else { return true }
        let accord = await notifications.demander()
        let maintenant = Date()
        surveilles[id] = Surveillance(
            id: id, nom: a.titre, nomReel: a.nom != nil, declencheur: declencheur,
            services: a.services, score: a.mesures.score,
            present: !a.mesures.perdu(maintenant), a: maintenant)
        sauver()
        ajusterEcran()
        return accord
    }

    func oublier(_ id: UUID) {
        surveilles[id] = nil
        sauver()
        ajusterEcran()
    }

    func changerPhase(actif: Bool) {
        guard self.actif != actif else { return }
        self.actif = actif
        if !actif { sauver() }
        ecouter()
    }

    // MARK: - Écoute

    /// iOS n'autorise l'arrière-plan que pour des services précis : on écoute alors
    /// seulement ceux des appareils surveillés.
    private func ecouter() {
        guard let central, central.state == .poweredOn else { return }
        central.stopScan()
        if actif {
            central.scanForPeripherals(
                withServices: nil,
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
        } else {
            let services = Set(surveilles.values.flatMap(\.services)).map { CBUUID(string: $0) }
            if !services.isEmpty { central.scanForPeripherals(withServices: services) }
        }
    }

    private func entendre(id: UUID, rssi: Int, nom: String?, indice: String?, services: [String]) {
        let maintenant = Date()
        let connu = appareils[id]
        var a = connu ?? Appareil(id: id)
        guard a.mesures.ajouter(rssi: rssi, a: maintenant) else { return }
        if let nom = nom?.trimmingCharacters(in: .whitespacesAndNewlines), !nom.isEmpty { a.nom = nom }
        a.indice = indice ?? a.indice
        if !services.isEmpty { a.services = services }
        if connu == nil || a.nom != connu?.nom || a.indice != connu?.indice || a.services != connu?.services {
            a.classer()
        }
        appareils[id] = a
        verifierAlerte(a, maintenant)
    }

    private func verifierAlerte(_ a: Appareil, _ maintenant: Date) {
        // Certains appareils changent d'identifiant : on accepte alors le même nom exact.
        let ancien = surveilles[a.id] ?? surveilles.values.first {
            $0.nomReel && $0.nom == a.nom && (appareils[$0.id]?.mesures.perdu(maintenant) ?? true)
        }
        guard var s = ancien else { return }
        if s.id != a.id {
            surveilles[s.id] = nil
            if cible == s.id { cible = a.id }
            s = s.avecIdentifiant(a.id)
        }
        if let nom = a.nom { s.nom = nom; s.nomReel = true }
        if !a.services.isEmpty { s.services = a.services }
        let notifier = s.mesurer(score: a.mesures.score, a: maintenant)
        surveilles[a.id] = s
        if notifier {
            notifications.envoyer(s)
            sauver()
        } else if maintenant.timeIntervalSince(derniereSauvegarde) > 30 {
            sauver()
        }
    }

    // MARK: - Rythme

    private func battre() {
        let maintenant = Date()
        if let debutDemo { simuler(maintenant.timeIntervalSince(debutDemo)) }
        if maintenant.timeIntervalSince(dernierTri) > 1.5 {
            dernierTri = maintenant
            trier(maintenant)
        }
        guard let cible, let a = appareils[cible], !a.mesures.perdu(maintenant) else { return }
        let score = a.mesures.score
        if let dernierBip, maintenant.timeIntervalSince(dernierBip) < intervalleBip(score: score) { return }
        dernierBip = maintenant
        guard actif else { return }
        bip.jouer(score: score, son: !muet)
    }

    private func trier(_ maintenant: Date) {
        for (id, a) in appareils where id != cible && a.mesures.age(maintenant) > delaiOubli {
            appareils[id] = nil
        }
        let nouveau = appareils.values
            .sorted { ($0.mesures.score, $0.id.uuidString) > ($1.mesures.score, $1.id.uuidString) }
            .map(\.id)
        if nouveau != ordre { ordre = nouveau }
    }

    /// iOS coupe l'écoute complète quand l'écran s'éteint : on le garde allumé si c'est utile.
    private func ajusterEcran() {
        UIApplication.shared.isIdleTimerDisabled = cible != nil || !surveilles.isEmpty
    }

    // MARK: - Mémoire

    private func charger() {
        guard let d = UserDefaults.standard.data(forKey: Self.cle),
              let v = try? JSONDecoder().decode([Surveillance].self, from: d) else { return }
        surveilles = Dictionary(v.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    private func sauver() {
        guard debutDemo == nil else { return }
        derniereSauvegarde = Date()
        if let d = try? JSONEncoder().encode(Array(surveilles.values)) {
            UserDefaults.standard.set(d, forKey: Self.cle)
        }
    }

    // MARK: - Démonstration (simulateur, sans Bluetooth)

    @ObservationIgnored private var prochaineDemo = 0.0
    private static let idsDemo = (0..<6).map { UUID(uuidString: "00000000-0000-0000-0000-00000000000\($0)")! }

    private func simuler(_ t: TimeInterval) {
        guard t >= prochaineDemo else { return }
        prochaineDemo = t + 0.2
        let ids = Self.idsDemo
        entendre(id: ids[0], rssi: Int(-66 - 30 * cos(t / 5)), nom: "Écouteurs de Léa", indice: nil, services: [])
        entendre(id: ids[1], rssi: -52 + Int(2 * sin(t * 7)), nom: "Clavier du bureau", indice: nil, services: [])
        entendre(id: ids[2], rssi: -63, nom: nil, indice: "iPhone, iPad, Mac ou Watch", services: [])
        entendre(id: ids[3], rssi: -78, nom: "Téléviseur du salon", indice: nil, services: [])
        entendre(id: ids[4], rssi: -91, nom: nil, indice: "Objet du réseau Localiser", services: [])
        entendre(id: ids[5], rssi: -95, nom: nil, indice: nil, services: [])
        if CommandLine.arguments.contains("--recherche"), cible == nil, t > 1 { chercher(ids[0]) }
        if CommandLine.arguments.contains("--alerte"), surveilles.isEmpty, t > 1 {
            surveilles[ids[0]] = Surveillance(
                id: ids[0], nom: "Écouteurs de Léa", nomReel: true, declencheur: .toutPres,
                services: [], score: 0, present: false, a: Date())
        }
    }
}

extension Radar: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            switch central.state {
            case .poweredOn: etat = .ecoute
            case .poweredOff: etat = .eteint
            case .unauthorized: etat = .refuse
            case .unsupported: etat = .indisponible
            default: etat = .demarrage
            }
            ecouter()
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any], rssi RSSI: NSNumber
    ) {
        MainActor.assumeIsolated {
            let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
            entendre(
                id: peripheral.identifier,
                rssi: RSSI.intValue,
                nom: advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name,
                indice: deviner(fabricant: advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data),
                services: services.map(\.uuidString))
        }
    }
}
