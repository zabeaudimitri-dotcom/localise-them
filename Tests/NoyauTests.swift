import XCTest
@testable import Noyau

final class NoyauTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_000_000)
    func t(_ s: TimeInterval) -> Date { t0.addingTimeInterval(s) }

    func testEchelleEtBips() {
        XCTAssertEqual(echelle(dbm: -100), 0)
        XCTAssertEqual(echelle(dbm: -35), 100)
        XCTAssertEqual(intervalleBip(score: 0), 1.5, accuracy: 0.001)
        XCTAssertEqual(intervalleBip(score: 100), 0.12, accuracy: 0.001)
    }

    func testMesuresAbsentesEtPics() {
        var m = Mesures()
        XCTAssertFalse(m.ajouter(rssi: 127, a: t0))
        XCTAssertFalse(m.ajouter(rssi: 0, a: t0))
        XCTAssertTrue(m.perdu(t0))
        for r in [-70, -70, -70, -30, -70] { m.ajouter(rssi: r, a: t0) }
        XCTAssertEqual(m.score, echelle(dbm: -70), accuracy: 0.01)
        XCTAssertFalse(m.perdu(t(7)))
        XCTAssertTrue(m.perdu(t(9)))
    }

    func testTendance() {
        var m = Mesures()
        for i in 0..<5 { m.ajouter(rssi: -90, a: t(Double(i))) }
        for i in 5..<8 { m.ajouter(rssi: -40, a: t(Double(i))) }
        XCTAssertEqual(m.tendance(t(7.5)), .approche)
        for i in 8..<14 { m.ajouter(rssi: -95, a: t(Double(i))) }
        XCTAssertEqual(m.tendance(t(13.5)), .eloigne)
    }

    func testDeviner() {
        XCTAssertEqual(deviner(fabricant: Data([0x4C, 0x00, 0x07, 0x19])), "AirPods ou Beats, sans doute")
        XCTAssertEqual(deviner(fabricant: Data([0x4C, 0x00])), "Appareil Apple")
        XCTAssertNil(deviner(fabricant: Data([0x4C])))
        XCTAssertNil(deviner(fabricant: nil))
    }

    func testFamille() {
        let noms: [(String, Famille)] = [
            ("Écouteurs de Léa", .audio), ("Galaxy Buds2 Pro", .audio), ("WH-1000XM4", .audio),
            ("Bose TV Speaker", .audio), ("Galaxy Watch6", .sante), ("Apple Watch de Dimitri", .sante),
            ("Mi Smart Band 8", .sante), ("iPhone de Dimitri", .ordinateurs), ("mac-5-home", .ordinateurs),
            ("Galaxy S24", .ordinateurs), ("[TV] Samsung 7 Series", .maison), ("Téléviseur du salon", .maison),
            ("Magic Keyboard", .saisie), ("Xbox Wireless Controller", .saisie), ("AirTag", .balises),
            ("XK-42", .autres), ("Machine", .autres),
        ]
        for (nom, attendu) in noms {
            XCTAssertEqual(Famille.deviner(nom: nom, indice: nil, services: []), attendu, nom)
        }
        XCTAssertEqual(Famille.deviner(nom: "XK-42", indice: nil, services: ["180A", "180D"]), .sante)
        XCTAssertEqual(Famille.deviner(nom: nil, indice: "iPhone, iPad, Mac ou Watch", services: []), .ordinateurs)
        XCTAssertEqual(Famille.deviner(nom: nil, indice: "AirPods ou Beats, sans doute", services: []), .audio)
        XCTAssertEqual(Famille.deviner(nom: nil, indice: "Objet du réseau Localiser", services: []), .balises)
        XCTAssertEqual(Famille.deviner(nom: nil, indice: nil, services: []), .autres)
    }

    func surveillance(_ d: Declencheur, score: Double = 0, present: Bool) -> Surveillance {
        Surveillance(id: UUID(), nom: "Casque", nomReel: true, declencheur: d,
                     services: [], score: score, present: present, a: t0)
    }

    func testDetecteUneSeuleFoisParArrivee() {
        var s = surveillance(.detecte, present: false)
        XCTAssertTrue(s.mesurer(score: 10, a: t(1)))
        XCTAssertFalse(s.mesurer(score: 10, a: t(2)))
        XCTAssertFalse(s.mesurer(score: 10, a: t(200)))   // absence courte
        XCTAssertTrue(s.mesurer(score: 10, a: t(501)))    // absent plus de 5 min
    }

    func testDejaPresentNeNotifiePas() {
        var s = surveillance(.detecte, present: true)
        XCTAssertFalse(s.mesurer(score: 80, a: t(1)))
        var p = surveillance(.toutPres, score: 80, present: true)
        XCTAssertFalse(p.mesurer(score: 80, a: t(1)))
    }

    func testToutPres() {
        var s = surveillance(.toutPres, score: 20, present: true)
        XCTAssertFalse(s.mesurer(score: 40, a: t(1)))
        XCTAssertTrue(s.mesurer(score: 70, a: t(2)))
        // Oscille autour du seuil pendant longtemps : pas de nouvelle alerte.
        for i in 0..<20 { XCTAssertFalse(s.mesurer(score: i % 2 == 0 ? 55 : 68, a: t(60 * Double(i + 1)))) }
        // S'éloigne plus de 5 min, puis revient.
        for i in 0..<7 { XCTAssertFalse(s.mesurer(score: 20, a: t(1300 + 60 * Double(i)))) }
        XCTAssertTrue(s.mesurer(score: 70, a: t(1700)))
    }

    func testSauvegarde() throws {
        var s = surveillance(.detecte, present: false)
        _ = s.mesurer(score: 10, a: t(1))
        var copie = try JSONDecoder().decode(Surveillance.self, from: JSONEncoder().encode(s))
        XCTAssertFalse(copie.mesurer(score: 10, a: t(2)))
    }
}
