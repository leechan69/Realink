// swift-tools-version: 5.8
import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Realink",
    platforms: [.iOS("16.0")],
    products: [
        .iOSApplication(
            name: "Realink",
            targets: ["AppModule"],
            bundleIdentifier: "com.leechan.realink",
            teamIdentifier: "",
            displayVersion: "1.0",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .heart),
            accentColor: .presetColor(.red),
            supportedDeviceFamilies: [.phone, .pad],
            supportedInterfaceOrientations: [.portrait],
            capabilities: [
                .bluetoothAlways(purposeString: "Menghubungkan ke Realme Band"),
                .healthKit(
                    shareUsageDescription: "Membaca izin Apple Health",
                    updateUsageDescription: "Menyimpan detak jantung dan langkah ke Apple Health"
                )
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: "Sources"
        )
    ]
)
