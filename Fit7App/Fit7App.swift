import DesignSystem
import SwiftUI

@main
struct Fit7App: App {
    private let container = AppContainer()

    var body: some Scene {
        WindowGroup {
            RootView(container: container)
                .limiteDeTextoFit7()
        }
    }
}
