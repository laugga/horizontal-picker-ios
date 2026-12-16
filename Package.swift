// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "HorizontalPicker",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(name: "HorizontalPicker", targets: ["HorizontalPicker"]),
    ],
    targets: [
        .target(
            name: "HorizontalPicker",
            resources: [
                .copy("Resources/tick.caf"),
            ]
        ),
        .testTarget(name: "HorizontalPickerTests", dependencies: ["HorizontalPicker"]),
    ]
)
