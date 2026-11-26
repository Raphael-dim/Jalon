import XCTest

final class JournalFlowTests: XCTestCase {
    @MainActor
    func testAlcoholAndTimestampOnlyFlowsPersist() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.buttons["New tracker"].waitForExistence(timeout: 10))
        let suffix = UUID().uuidString.prefix(5)
        let alcohol = "Alcohol \(suffix)"
        let vape = "Vaping \(suffix)"

        create("Alcohol", named: alcohol, in: app)
        app.buttons.containing(.staticText, identifier: alcohol).firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "tracker-next-milestone").firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "tracker-key-stats").firstMatch.exists)
        let average = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Average streak")).firstMatch
        XCTAssertTrue(average.exists)
        let detailPreview = XCTAttachment(screenshot: app.screenshot())
        detailPreview.name = "Details and next milestone"
        detailPreview.lifetime = .keepAlways
        add(detailPreview)
        app.buttons["tracker-progress"].tap()
        XCTAssertTrue(app.staticTexts["In detail"].waitForExistence(timeout: 5))
        let gap = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Time to match your record")).firstMatch
        XCTAssertTrue(gap.exists)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Log a slip"].tap()
        XCTAssertTrue(app.staticTexts["What did you drink?"].exists)
        XCTAssertTrue(app.staticTexts["How many drinks?"].exists)
        app.buttons["Wine"].tap()
        app.buttons["Increase"].tap()
        app.buttons["Increase"].tap()
        app.buttons["Save"].tap()
        let history = app.buttons["tracker-history"]
        XCTAssertTrue(history.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Wine · 2 drinks"].exists)
        history.tap()
        let entry = app.staticTexts["Wine · 2 drinks"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.navigationBars["History"].waitForExistence(timeout: 5))
        XCTAssertTrue(entry.exists)
        entry.tap()
        XCTAssertTrue(app.navigationBars["Edit entry"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        create("Vaping", named: vape, in: app)
        app.buttons.containing(.staticText, identifier: vape).firstMatch.tap()
        app.buttons["Log a slip"].tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "entry-timestamp").firstMatch.exists)
        XCTAssertFalse(app.staticTexts["How many drinks?"].exists)
        app.buttons["Save"].tap()
        app.terminate()
        app.launch()
        let vapingCard = app.buttons.containing(.staticText, identifier: vape).firstMatch
        let alcoholCard = app.buttons.containing(.staticText, identifier: alcohol).firstMatch
        XCTAssertTrue(vapingCard.waitForExistence(timeout: 10))
        XCTAssertTrue(alcoholCard.exists)
        XCTAssertEqual(vapingCard.frame.height, alcoholCard.frame.height, accuracy: 1)
        XCTAssertEqual(vapingCard.frame.width, alcoholCard.frame.width, accuracy: 1)
    }

    @MainActor
    func testIconCanBePreviewedBeforeApplying() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        let iconSetting = app.buttons["App icon"]
        guard iconSetting.waitForExistence(timeout: 4) else { throw XCTSkip("Alternate icons are unavailable on this simulator.") }
        iconSetting.tap()
        let options = ["AppIcon", "AppIconPaper", "AppIconGraphite"].map { app.buttons["app-icon-choice-\($0)"] }
        XCTAssertTrue(options[0].waitForExistence(timeout: 5))
        let original = try XCTUnwrap(options.first(where: { $0.isSelected }))
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "app-icon-preview").firstMatch.exists)
        let apply = app.buttons["Apply icon"]
        XCTAssertFalse(apply.exists)
        let selected = try XCTUnwrap(options.last(where: { !$0.isSelected }))
        selected.tap()
        XCTAssertTrue(apply.exists)
        let iconPreview = XCTAttachment(screenshot: app.screenshot())
        iconPreview.name = "Icon preview before applying"
        iconPreview.lifetime = .keepAlways
        add(iconPreview)
        original.tap()
        XCTAssertFalse(apply.exists)
    }

    @MainActor
    func testNewCatalogShowsCommonGoalsWithoutDataEntrySubtitles() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.buttons["New tracker"].waitForExistence(timeout: 10))
        app.buttons["New tracker"].tap()
        let alcohol = app.buttons.containing(.staticText, identifier: "Alcohol").firstMatch
        XCTAssertTrue(alcohol.waitForExistence(timeout: 5))
        let subtitle = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Drink type and count")).firstMatch
        XCTAssertFalse(subtitle.exists)

        app.segmentedControls.buttons["Goals"].tap()
        XCTAssertTrue(app.staticTexts["Sports and movement"].waitForExistence(timeout: 5))
        let walking = app.buttons.containing(.staticText, identifier: "Walking").firstMatch
        XCTAssertTrue(walking.waitForExistence(timeout: 5))
        walking.tap()
        let target = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "4 sessions per week")).firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: 5))
    }

    @MainActor
    func testSystemAppLanguageLocalizesHomeAndBuiltInPresets() {
        let cases = [
            (language: "en", region: "en_US", newTracker: "New tracker", preset: "Alcohol"),
            (language: "fr", region: "fr_FR", newTracker: "Nouveau suivi", preset: "Alcool"),
            (language: "es", region: "es_ES", newTracker: "Nuevo seguimiento", preset: "Alcohol"),
            (language: "de", region: "de_DE", newTracker: "Neuer Tracker", preset: "Alkohol"),
            (language: "it", region: "it_IT", newTracker: "Nuovo monitoraggio", preset: "Alcol"),
            (language: "pt-BR", region: "pt_BR", newTracker: "Novo acompanhamento", preset: "Álcool"),
            (language: "nl", region: "nl_NL", newTracker: "Nieuwe tracker", preset: "Alcohol")
        ]
        for example in cases {
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(\(example.language))", "-AppleLocale", example.region]
            app.launch()
            let button = app.buttons[example.newTracker]
            if button.waitForExistence(timeout: 5) {
                button.tap()
                XCTAssertTrue(app.staticTexts[example.preset].waitForExistence(timeout: 5), example.language)
            } else {
                XCTFail("Missing new tracker button for \(example.language)")
            }
            app.terminate()
        }
    }

    @MainActor
    private func create(_ preset: String, named name: String, in app: XCUIApplication) {
        app.buttons["New tracker"].tap()
        app.buttons.containing(.staticText, identifier: preset).firstMatch.tap()
        let field = app.textFields["Name"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: preset.count) + name)
        app.buttons["Create"].tap()
    }
}
