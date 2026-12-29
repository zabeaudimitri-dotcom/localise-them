import AVFoundation
import UIKit

/// Un son court et une vibration, joués ensemble.
@MainActor
final class Bip {
    private var lecteurs: [AVAudioPlayer] = []
    private var tour = 0
    private let vibration = UIImpactFeedbackGenerator(style: .medium)

    func preparer() {
        vibration.prepare()
        guard lecteurs.isEmpty else { return }
        // S'entend même en mode silencieux, sans couper la musique.
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        let son = Self.creerSon()
        // Plusieurs lecteurs : les bips rapides ne se coupent pas entre eux.
        lecteurs = (0..<4).compactMap { _ in try? AVAudioPlayer(data: son) }
        lecteurs.forEach { $0.prepareToPlay() }
    }

    func jouer(score: Double, son: Bool) {
        vibration.impactOccurred(intensity: 0.4 + 0.6 * score / 100)
        vibration.prepare()
        guard son, !lecteurs.isEmpty else { return }
        tour = (tour + 1) % lecteurs.count
        lecteurs[tour].currentTime = 0
        lecteurs[tour].play()
    }

    /// WAV mono 16 bits, 60 ms, 1 200 Hz, attaque et fin douces.
    private static func creerSon() -> Data {
        let n = 2646, hz = 44100
        var d = Data()
        func ajouter<T: FixedWidthInteger>(_ v: T) {
            withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) }
        }
        d.append(contentsOf: "RIFF".utf8)
        ajouter(UInt32(36 + n * 2))
        d.append(contentsOf: "WAVEfmt ".utf8)
        ajouter(UInt32(16)); ajouter(UInt16(1)); ajouter(UInt16(1))
        ajouter(UInt32(hz)); ajouter(UInt32(hz * 2)); ajouter(UInt16(2)); ajouter(UInt16(16))
        d.append(contentsOf: "data".utf8)
        ajouter(UInt32(n * 2))
        for i in 0..<n {
            let enveloppe = sin(Double.pi * Double(i) / Double(n))
            let onde = sin(2 * Double.pi * 1200 * Double(i) / Double(hz))
            ajouter(Int16(16000 * enveloppe * onde))
        }
        return d
    }
}
