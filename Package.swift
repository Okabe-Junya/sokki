// swift-tools-version: 6.2
import PackageDescription

// Dependency-free by design: every layer is built on Apple frameworks
// (Speech, AVFoundation, AppKit, CoreGraphics) shipped with macOS 26.
let package = Package(
  name: "sokki",
  platforms: [.macOS(.v26)],
  products: [
    .executable(name: "Sokki", targets: ["Sokki"]),
    .executable(name: "SokkiInputMethod", targets: ["SokkiInputMethod"]),
  ],
  targets: [
    .target(name: "HotkeyKit"),
    .target(name: "AudioCapture"),
    .target(name: "Transcription", dependencies: ["AudioCapture"]),
    .target(name: "CMach"),
    .target(name: "TextInsertion", dependencies: ["CMach"]),
    .target(name: "Cleanup"),
    .target(name: "ActivityLog"),
    .target(name: "SoftwareUpdate"),
    .executableTarget(
      name: "Sokki",
      dependencies: [
        "HotkeyKit", "AudioCapture", "Transcription", "TextInsertion", "Cleanup", "ActivityLog",
        "SoftwareUpdate",
      ]
    ),
    .executableTarget(name: "SokkiInputMethod", dependencies: ["TextInsertion"]),
    .testTarget(name: "HotkeyKitTests", dependencies: ["HotkeyKit"]),
    .testTarget(name: "AudioCaptureTests", dependencies: ["AudioCapture"]),
    .testTarget(
      name: "TranscriptionTests",
      dependencies: ["Transcription"],
      resources: [.copy("Fixtures")]
    ),
    .testTarget(name: "TextInsertionTests", dependencies: ["TextInsertion", "CMach"]),
    .testTarget(name: "CleanupTests", dependencies: ["Cleanup"]),
    .testTarget(name: "ActivityLogTests", dependencies: ["ActivityLog"]),
    .testTarget(name: "SoftwareUpdateTests", dependencies: ["SoftwareUpdate"]),
  ]
)
