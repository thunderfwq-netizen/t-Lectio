import XCTest

final class PDFTakipUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments.append("-UITesting")
        app.launch()
    }

    func testAppLaunchAndEmptyStateVisible() {
        let title = app.staticTexts["emptyStateTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "Ilk acilis basligi gorunmeli")
        let importBtn = app.buttons["importPDFButton"]
        XCTAssertTrue(importBtn.exists, "PDF secme dugmesi gorunmeli")
    }

    func testOpenAndDismissLibrarySheet() {
        let libraryButton = app.buttons["libraryButton"]
        XCTAssertTrue(libraryButton.waitForExistence(timeout: 5))
        libraryButton.tap()

        let navBar = app.navigationBars.firstMatch
        XCTAssertTrue(navBar.waitForExistence(timeout: 4))
        app.swipeDown()
    }

    func testOpenLearningIntelligenceSheet() {
        let learningButton = app.buttons["learningButton"]
        XCTAssertTrue(learningButton.waitForExistence(timeout: 5))
        learningButton.tap()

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
        XCTAssertTrue(menuButton.waitForExistence(timeout: 5))
        menuButton.tap()

        let settingsItem = app.buttons["Ayarlar"]
        XCTAssertTrue(settingsItem.waitForExistence(timeout: 4))
        settingsItem.tap()

        XCTAssertFalse(app.switches["diagnosticsHUDToggle"].exists)
        let trigger = app.staticTexts["stealthHUDTrigger"]
        var scrolls = 0
        while !trigger.isHittable && scrolls < 8 {
            app.swipeUp()
            scrolls += 1
        }
        XCTAssertTrue(trigger.waitForExistence(timeout: 3), "Sürüm numarası görünmeli")
        XCTAssertTrue(trigger.isHittable)
        for _ in 0..<5 {
            trigger.tap()
        }

        let doneBtn = app.buttons["settingsDoneButton"]
        if doneBtn.exists {
            doneBtn.tap()
        } else {
            app.swipeDown()
        }

        let hud = app.otherElements["stealthDiagnosticsHUD"]
        XCTAssertTrue(hud.waitForExistence(timeout: 4) || app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'MB'")).firstMatch.waitForExistence(timeout: 3))
    }
}
