import XCTest

/// Real application-driven tests, run unchanged on iPhone and iPad. The launch
/// flags select and reset the app's isolated UI-test data directory.
@MainActor
final class NeoMobileUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--neo-ui-testing", "--neo-ui-reset"]
        app.launch()
        let hasFormula = formula.waitForExistence(timeout: 30)
        if !hasFormula { print(app.debugDescription) }
        XCTAssertTrue(hasFormula, "The modern formula text view must appear after launch.")
        ready(app.buttons["document-menu"], "The calculator must finish loading before interaction.")
    }

    override func tearDownWithError() throws {
        if let run = testRun, run.failureCount > 0, app != nil { screenshot("Failure") }
        app?.terminate()
        app = nil
    }

    func testHighPrecisionCalculation() {
        let expression = "9007199254740993-9007199254740992"
        enter(expression)
        expect(NSPredicate(format: "value == %@", expression), on: formula, "Formula entry must retain every digit.")
        let calculate = app.buttons["calculate"]
        ready(calculate, "Calculate must be available for the entered expression.")
        calculate.tap()
        let result = app.staticTexts.matching(NSPredicate(format: "label == %@", "=1")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 30), "The original-precision engine must produce exactly =1.")
        expect(NSPredicate(format: "value == '' OR value == nil"), on: formula, "Submitting the formula must clear its draft.")
        screenshot("High precision result")
    }

    func testClassicModernRoundTripPreservesDraft() {
        let draft = "radius=2,5m"
        enter(draft)
        selectAction("Klassische Ansicht")
        let classic = app.textViews["classic-editor"]
        XCTAssertTrue(classic.waitForExistence(timeout: 15), "The Classic editor must replace the modern composer.")
        expect(NSPredicate(format: "value == %@", draft), on: classic, "Classic must retain the unfinished draft verbatim.")
        screenshot("Classic with unfinished draft")
        selectAction("Moderne Ansicht")
        XCTAssertTrue(formula.waitForExistence(timeout: 15), "Switching back must restore the modern composer.")
        expect(NSPredicate(format: "value == %@", draft), on: formula, "Switching modes must not lose or evaluate the draft.")
        screenshot("Modern draft restored")
    }

    func testSettingsSwitchFromGermanToEnglish() {
        selectAction("Einstellungen")
        let language = app.descendants(matching: .any).matching(identifier: "settings-language").firstMatch
        ready(language, "The settings language picker must be accessible.")
        language.tap()
        let english = app.buttons["English"].firstMatch
        if english.waitForExistence(timeout: 5) {
            english.tap()
        } else {
            let option = app.staticTexts["English"].firstMatch
            ready(option, "The English language option must be offered.")
            option.tap()
        }
        let done = app.buttons["Done"].firstMatch
        ready(done, "Settings actions must switch to English immediately.")
        screenshot("English settings")
        done.tap()
        openMenu()
        XCTAssertTrue(app.buttons["Overview"].waitForExistence(timeout: 10), "The main menu must also use English.")
        revealAction("Settings")
        XCTAssertTrue(app.buttons["Settings"].exists, "The settings menu action must be translated.")
        screenshot("English main menu")
    }

    func testOverviewUsesSidebarOrSheetAndCanClose() {
        selectAction("Übersicht")
        let sidebar = app.descendants(matching: .any).matching(identifier: "overview-sidebar").firstMatch
        let sheet = app.navigationBars["Übersicht"]
        // Discover the actual presentation, rather than assuming a particular
        // model, orientation or point width. This also covers iPad multitasking.
        if sidebar.waitForExistence(timeout: 5) {
            screenshot("Wide overview sidebar")
            selectAction("Übersicht")
            expect(NSPredicate(format: "exists == false"), on: sidebar, "The wide overview must toggle closed.")
        } else {
            XCTAssertTrue(sheet.waitForExistence(timeout: 10), "Compact layouts must present the overview as a sheet.")
            screenshot("Compact overview sheet")
            let done = app.buttons["Fertig"].firstMatch
            ready(done, "The overview sheet must provide a close action.")
            done.tap()
            expect(NSPredicate(format: "exists == false"), on: sheet, "The compact overview must dismiss.")
        }
        ready(formula, "The formula input must remain available after closing the overview.")
        screenshot("Overview closed")
    }

    private var formula: XCUIElement { app.textViews["formula-input"] }

    private func enter(_ expression: String) {
        ready(formula, "Formula input must be editable and visible.")
        formula.tap()
        formula.typeText(expression)
    }

    private func openMenu() {
        let menu = app.buttons["document-menu"]
        ready(menu, "The document actions menu must be available.")
        menu.tap()
        // Every locale places Overview first; this condition waits for the
        // menu presentation animation without using an arbitrary sleep.
        let first = app.buttons.matching(NSPredicate(format: "label == 'Übersicht' OR label == 'Overview'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10), "The actions menu must open.")
    }

    private func selectAction(_ title: String) {
        openMenu()
        revealAction(title)
        let item = app.buttons[title].firstMatch
        ready(item, "The menu action '\(title)' must be reachable.")
        item.tap()
    }

    private func revealAction(_ title: String) {
        let item = app.buttons[title].firstMatch
        for _ in 0..<5 {
            if item.exists && item.isHittable { return }
            // Native menus can scroll on compact devices. Scroll their native
            // menu/list container; never rely on fixed screen coordinates.
            let candidates = [app.menus.firstMatch, app.collectionViews.firstMatch, app.tables.firstMatch]
            guard let container = candidates.first(where: { $0.exists && $0.isHittable }) else { return }
            container.swipeUp()
        }
    }

    private func ready(_ element: XCUIElement, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        expect(NSPredicate(format: "exists == true AND hittable == true AND enabled == true"),
               on: element, message, file: file, line: line)
    }

    private func expect(_ predicate: NSPredicate, on element: XCUIElement, _ message: String,
                        file: StaticString = #filePath, line: UInt = #line) {
        let condition = XCTNSPredicateExpectation(predicate: predicate, object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [condition], timeout: 20), .completed, message, file: file, line: line)
    }

    private func screenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
