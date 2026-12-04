import Foundation
import Testing

/// The tests are hosted by the app, so `Bundle.main` is GymSpotSolo.app.
@Suite struct InfoPlistTests {
    /// AC-2.5: the app never asks for the microphone (also AC-9.9, specs/10).
    @Test func noMicrophoneUsageDescription() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") == nil)
    }

    /// AC-2.3 (runtime side): the App Store target is not built with recording mode.
    @Test func hostAppIsNotTheBetaTarget() {
        #expect(Bundle.main.executableURL?.lastPathComponent == "GymSpotSolo")
    }

    /// AC-2.7 (specs/02 "Dağıtım"): an icon App Store Connect accepts, and the export-compliance answer in the plist.
    @Test func iconAndEncryptionDeclaration() throws {
        let icons = try #require(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let primary = try #require(icons["CFBundlePrimaryIcon"] as? [String: Any])
        #expect((primary["CFBundleIconName"] as? String) == "AppIcon")
        // the compiled asset catalog that holds it (an app icon is not loadable with UIImage(named:))
        #expect(Bundle.main.url(forResource: "Assets", withExtension: "car") != nil)
        #expect((Bundle.main.object(forInfoDictionaryKey: "ITSAppUsesNonExemptEncryption") as? Bool) == false)
    }
}
