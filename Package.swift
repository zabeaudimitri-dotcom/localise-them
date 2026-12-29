// swift-tools-version:5.9
// Sert uniquement à tester la logique (dossier Noyau) avec « swift test ».
import PackageDescription

let package = Package(
    name: "Noyau",
    targets: [
        .target(name: "Noyau", path: "Noyau"),
        .testTarget(name: "NoyauTests", dependencies: ["Noyau"], path: "Tests"),
    ]
)
