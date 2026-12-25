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

    private func tapVisibleCenter(of element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let frame = element.frame
        let appFrame = app.frame
        let center = CGPoint(x: frame.midX, y: frame.midY)
        guard !frame.isEmpty, !appFrame.isEmpty, appFrame.contains(center) else {
            XCTFail("Dokunulacak öğe ekran dışında: \(element.identifier)", file: file, line: line)
            return
        }
        app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
            .withOffset(CGVector(dx: center.x - appFrame.minX, dy: center.y - appFrame.minY))
            .tap()
    }

    func testOpenSettingsAndStealthHUDFiveTapToggle() {
        // Native SwiftUI Menu on the navigation bar can report an AX hit point
        // of (-1,-1) on some simulator runtimes even with a visible frame.
        // Tap its actual on-screen center instead of asking AX to scroll it.
        let menuButton = app.buttons["menuButton"].firstMatch
        XCTAssertTrue(menuButton.waitForExistence(timeout: 5))
        tapVisibleCenter(of: menuButton)

        let identifiedItem = app.descendants(matching: .any)["settingsMenuItem"].firstMatch
        let settingsItem = identifiedItem.waitForExistence(timeout: 2)
            ? identifiedItem : app.buttons["Ayarlar"].firstMatch
        XCTAssertTrue(settingsItem.waitForExistence(timeout: 4), "Menü açılmalı ve Ayarlar görünmeli")
        if settingsItem.isHittable {
            settingsItem.tap()
        } else {
            tapVisibleCenter(of: settingsItem)
        }
        XCTAssertTrue(app.navigationBars["Ayarlar"].waitForExistence(timeout: 5))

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
