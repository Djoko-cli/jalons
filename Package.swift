// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Jalons",
    platforms: [.macOS(.v15), .iOS("27.0")],
    products: [
        .executable(name: "Jalons", targets: ["Jalons"]),
        .library(name: "JalonsSnapshot", targets: ["JalonsSnapshot"]),
        .library(name: "JalonsCore", targets: ["JalonsCore"]),
    ],
    targets: [
        // Le lecteur de plans, copié d'Orchestre (voir l'en-tête de ses fichiers).
        .target(name: "PlanParsing"),
        // Le contrat avec l'iPhone : Foundation seul.
        .target(name: "JalonsSnapshot"),
        .target(name: "JalonsCore", dependencies: ["PlanParsing", "JalonsSnapshot"]),
        .executableTarget(name: "Jalons", dependencies: ["JalonsCore"]),
        .testTarget(name: "PlanParsingTests", dependencies: ["PlanParsing"]),
        .testTarget(name: "JalonsCoreTests", dependencies: ["JalonsCore", "PlanParsing", "JalonsSnapshot"]),
        .testTarget(name: "JalonsSnapshotTests", dependencies: ["JalonsSnapshot"]),
        .testTarget(name: "JalonsAppTests", dependencies: ["Jalons"]),
    ]
)
