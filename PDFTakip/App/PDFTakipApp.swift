import SwiftUI
import UserNotifications

/// Yerel bildirimleri (ön plan + arka plan Time-Sensitive) ve bildirime dokunarak uygulamaya dönüşü yönetir.
final class TurnAlertNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = TurnAlertNotificationDelegate()
    static let turnAlertCategoryID = "TLECTIO_TURN_ALERT"
    static let returnActionID = "TLECTIO_RETURN_TO_APP"

    var onReturnToAppRequested: (() -> Void)?

    func configure() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let returnAction = UNNotificationAction(
            identifier: Self.returnActionID,
            title: "Uygulamaya Dön",
            options: [.foreground]
        )
        let category = UNNotificationCategory(
            identifier: Self.turnAlertCategoryID,
            actions: [returnAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        center.setNotificationCategories([category])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        DispatchQueue.main.async { [weak self] in
            self?.onReturnToAppRequested?()
        }
        completionHandler()
    }
}

@main
struct PDFTakipApp: App {
    /// Birim testi (XCTest) çalışırken tam UI / bildirim / persistence başlangıcını atlayarak host açılışını hızlandırır.
    private static let isRunningUnitTests: Bool = {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }()

    @State private var viewModel: ReaderViewModel?

    init() {
        guard !Self.isRunningUnitTests else { return }
        _viewModel = State(initialValue: ReaderViewModel())
        TurnAlertNotificationDelegate.shared.configure()
    }

    var body: some Scene {
        WindowGroup {
            if let viewModel {
                ContentView()
                    .environment(viewModel)
                    .preferredColorScheme(viewModel.settings.theme.preferredColorScheme)
                    .onAppear {
                        TurnAlertNotificationDelegate.shared.onReturnToAppRequested = { [weak viewModel] in
                            viewModel?.handleNotificationReturnToApp()
                        }
                    }
            } else {
                Color.clear
            }
        }
    }
}
