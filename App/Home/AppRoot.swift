import SwiftData
import SwiftUI

enum AppStart {
    /// Onboarding until the adult confirmation is stored (specs/12 O2, specs/10 "Yaş").
    static func needsOnboarding(profiles: [Profile]) -> Bool { profiles.first?.adultConfirmedAt == nil }
}

/// The first launch (O1–O9), then the tabs: Bugün · Hareketler · İlerleme · Ayarlar (specs/12 "Gezinme").
struct AppRoot: SwiftUI.View {
    @Query private var profiles: [Profile]

    var body: some SwiftUI.View {
        content.environment(\.figureStyle, profiles.first?.figure.flatMap(FigureStyle.init))
    }

    @ViewBuilder private var content: some SwiftUI.View {
        if AppStart.needsOnboarding(profiles: profiles) {
            OnboardingView()
        } else {
            RootView()
        }
    }
}
