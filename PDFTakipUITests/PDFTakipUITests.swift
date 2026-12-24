import XCTest

final class PDFTakipUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments.append("-UITesting")
        app.launch()
    }

    private func safeTap(_ element: XCUIElement, timeout: TimeInterval = 5) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout))
        if element.isHittable {
            element.tap()
        } else {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
    }

    func testAppLaunchAndEmptyStateVisible() {
        let title = app.staticTexts["emptyStateTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Ilk acilis basligi gorunmeli")
        let importBtn = app.buttons["importPDFButton"]
        XCTAssertTrue(importBtn.exists, "PDF secme dugmesi gorunmeli")
    }

    func testOpenAndDismissLibrarySheet() {
        let libraryButton = app.buttons["libraryButton"]
        safeTap(libraryButton)

        let navBar = app.navigationBars.firstMatch
        XCTAssertTrue(navBar.waitForExistence(timeout: 4))
        app.swipeDown()
    }

    func testOpenLearningIntelligenceSheet() {
        let learningButton = app.buttons["learningButton"]
        safeTap(learningButton)

        let navBar = app.navigationBars.firstMatch
        XCTAssertTrue(navBar.waitForExistence(timeout: 4))
        app.swipeDown()
    }

    func testSwitchViewModeBetweenPDFAndFocus() {
        let picker = app.segmentedControls["viewModePicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        let buttons = picker.buttons
        XCTAssertGreaterThanOrEqual(buttons.count, 2)
        buttons.element(boundBy: 1).tap()
        buttons.element(boundBy: 0).tap()
    }

    func testOpenSettingsAndStealthHUDFiveTapToggle() {
        let menuButton = app.buttons["menuButton"]
        safeTap(menuButton)

        let settingsItem = app.buttons["Ayarlar"]
        safeTap(settingsItem, timeout: 4)

        let trigger = app.staticTexts["stealthHUDTrigger"]
        var scrolls = 0
        while !trigger.exists && scrolls < 6 {
            app.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(trigger.waitForExistence(timeout: 3), "Gizli HUD tetikleyicisi gorunmeli")

        if trigger.isHittable {
            trigger.tap(withNumberOfTaps: 5, numberOfTouches: 1)
        } else {
            let coord = trigger.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            for _ in 0..<5 {
                coord.tap()
            }
        }

        let doneBtn = app.buttons["settingsDoneButton"]
        if doneBtn.exists {
            safeTap(doneBtn, timeout: 3)
        } else {
            app.swipeDown()
        }

        let hud = app.descendants(matching: .any)["stealthDiagnosticsHUD"].firstMatch
        let mbText = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'MB'")).firstMatch
        XCTAssertTrue(hud.waitForExistence(timeout: 5) || mbText.waitForExistence(timeout: 3))
    }
}
