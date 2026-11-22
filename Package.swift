// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "Vitals", platforms: [.macOS(.v14)], products: [.executable(name: "Vitals", targets: ["Vitals"])], targets: [.executableTarget(name: "Vitals"), .testTarget(name: "VitalsTests", dependencies: ["Vitals"])])
