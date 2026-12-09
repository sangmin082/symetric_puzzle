// swift-tools-version:5.9
// 게임 엔진만 묶은 패키지 — Mac 없이(리눅스/CI) `swift test`로 규칙과 1,200문제를 검증한다.
// 앱 타깃은 SymmetryPuzzle.xcodeproj가 같은 소스를 직접 컴파일한다.
import PackageDescription

let package = Package(
    name: "SymmetryCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SymmetryCore", targets: ["SymmetryCore"]),
    ],
    targets: [
        .target(
            name: "SymmetryCore",
            path: "SymmetryPuzzle",
            exclude: ["App", "Views", "Assets.xcassets", "Info.plist", "SymmetryPuzzle.entitlements", "PrivacyInfo.xcprivacy",
                      "InfoPlist.xcstrings", "Localizable.xcstrings"],
            sources: ["Engine"]
        ),
        .testTarget(
            name: "SymmetryCoreTests",
            dependencies: ["SymmetryCore"],
            path: "Tests/SymmetryCoreTests"
        ),
    ]
)
