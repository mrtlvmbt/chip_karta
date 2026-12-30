// swift-tools-version:5.9
import PackageDescription

var targets: [Target] = [
    .target(name: "ChipKartaCore"),
    .testTarget(name: "ChipKartaCoreTests", dependencies: ["ChipKartaCore"]),
]

#if os(macOS)
targets += [
    .target(name: "CPCSC", linkerSettings: [.linkedFramework("PCSC")]),
    .executableTarget(name: "ChipKarta", dependencies: ["ChipKartaCore", "CPCSC"]),
]
#endif

let package = Package(
    name: "ChipKarta",
    platforms: [.macOS(.v13)],
    targets: targets
)
