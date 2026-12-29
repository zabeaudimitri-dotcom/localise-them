import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
    static let glace = Color(hex: 0xE1ECF4)
    static let encre = Color(hex: 0x122F4D)
    static let encreDouce = Color(hex: 0x4A647E)
    static let brume = Color(hex: 0x566676)

    /// Du plus froid au plus chaud. Le blanc reste lisible sur chaque étape.
    static func temperature(_ score: Double) -> Color {
        let etapes: [(Double, (Double, Double, Double))] = [
            (0, (27, 75, 134)), (35, (75, 76, 174)), (60, (158, 55, 143)),
            (80, (201, 53, 86)), (100, (212, 54, 28)),
        ]
        let i = min(etapes.count - 2, max(0, (etapes.firstIndex { score <= $0.0 } ?? etapes.count) - 1))
        let (a, b) = (etapes[i], etapes[i + 1])
        let t = min(1, max(0, (score - a.0) / (b.0 - a.0)))
        func m(_ x: Double, _ y: Double) -> Double { (x + (y - x) * t) / 255 }
        return Color(red: m(a.1.0, b.1.0), green: m(a.1.1, b.1.1), blue: m(a.1.2, b.1.2))
    }
}

extension Font {
    static func chiffre(_ taille: CGFloat) -> Font { .custom("Unbounded-SemiBold", fixedSize: taille) }
    static func titre(_ taille: CGFloat, _ style: TextStyle) -> Font {
        .custom("Unbounded-SemiBold", size: taille, relativeTo: style)
    }
    static func gras(_ taille: CGFloat, _ style: TextStyle = .body) -> Font {
        .custom("InstrumentSans-SemiBold", size: taille, relativeTo: style)
    }
    static func texte(_ taille: CGFloat, _ style: TextStyle = .body) -> Font {
        .custom("InstrumentSans-Medium", size: taille, relativeTo: style)
    }
}

/// Bouton en capsule, dans la couleur de l'encre courante.
struct BoutonCapsule: ButtonStyle {
    var couleur: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.gras(16))
            .foregroundStyle(couleur)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(couleur.opacity(configuration.isPressed ? 0.30 : 0.14), in: Capsule())
    }
}
