// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Titron",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "TitronCore"),
        .target(name: "AudioCapture", dependencies: ["TitronCore"]),
        .executableTarget(name: "titron-bench", dependencies: ["AudioCapture"]),
        .target(name: "SpeechAudioCpp", dependencies: ["TitronCore", "audiocpp"]),
        .target(name: "TranslationLlama", dependencies: ["TitronCore", "llama"]),
        .executableTarget(name: "titron-models", dependencies: ["SpeechAudioCpp", "TranslationLlama"]),
        .executableTarget(name: "Titron", dependencies: ["AudioCapture", "SpeechAudioCpp", "TranslationLlama"]),
        // Made by scripts/audiocpp.sh.
        .binaryTarget(name: "audiocpp", path: "Frameworks/audiocpp.xcframework"),
        // llama.cpp 1.2.0. The release itself has no framework, its build b13368 does.
        .binaryTarget(name: "llama", url: "https://github.com/ggml-org/llama.cpp/releases/download/b13368/llama-b13368-xcframework.zip",
                      checksum: "00ecc2c07b9f3c8fbbc428015e11757b431eec126ef8761b5f67dc18fa40fef6"),
        .testTarget(name: "TitronCoreTests", dependencies: ["TitronCore"]),
        .testTarget(name: "AudioCaptureTests", dependencies: ["AudioCapture"]),
        .testTarget(name: "TitronTests", dependencies: ["Titron"]),
    ]
)
