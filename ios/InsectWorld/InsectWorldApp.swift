import SwiftUI

@main
struct InsectWorldApp: App {
    @State private var appModel = AppModel()

    var body: some Scene {
        WindowGroup {
            AppView(model: appModel)
                .tint(AppTheme.bronze)
                .onOpenURL { url in
                    appModel.openDeepLink(url)
                }
        }
    }
}
