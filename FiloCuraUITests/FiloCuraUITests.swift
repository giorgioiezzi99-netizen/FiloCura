//
//  FiloCuraUITests.swift
//  FiloCuraUITests
//
//  Created by Giorgio Iezzi on 2026-05-13.
//

import XCTest

final class FiloCuraUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testPrimarySectionsAndSheetsAreReachable() throws {
        var app = launchApp(on: "Oggi")
        assertVisible("Oggi", in: app)
        tapButton("Aggiungi", in: app)
        assertVisible("Visita", in: app)
        assertVisible("Spesa", in: app)
        dismissSheet(in: app)
        app.terminate()

        app = launchApp(on: "Agenda")
        assertVisible("Agenda", in: app)
        tapButton("Mese", in: app)
        assertVisible(currentMonthTitle(), in: app)
        tapButton("Giorno", in: app)
        tapButton("Aggiungi", in: app)
        assertVisible("Nuovo evento", in: app)
        dismissSheet(in: app)
        app.terminate()

        app = launchApp(on: "Fascicolo")
        assertVisible("Fascicolo", in: app)
        tapButton("Aggiungi", in: app)
        assertVisible("Aggiungi medico", in: app)
        dismissSheet(in: app)
        app.terminate()

        app = launchApp(on: "Farmaci")
        assertVisible("Farmaci", in: app)
        tapButton("Notifiche", in: app)
        assertVisible("Notifiche farmaci", in: app)
        dismissSheet(in: app)
        tapButton("Aggiungi", in: app)
        assertVisible("Aggiungi terapia", in: app)
        dismissSheet(in: app)
        app.terminate()

        app = launchApp(on: "Spese")
        assertVisible("Spese", in: app)
        tapButton("Aggiungi", in: app)
        assertVisible("Nuova spesa", in: app)
        dismissSheet(in: app)
        tapButtonContaining("Rimborsi", in: app)
        assertVisible("Rimborsi da saldare", in: app)
        app.terminate()

        app = launchApp(on: "Compiti")
        assertVisible("Compiti", in: app)
        tapButton("Aggiungi", in: app)
        assertVisible("Nuovo compito", in: app)
        dismissSheet(in: app)
        tapButton("Dettaglio", in: app)
        assertVisible("Dettaglio compito", in: app)
        assertVisible("Modifica", in: app)
        dismissSheet(in: app)
        app.terminate()

        app = launchApp(on: "Bacheca")
        assertVisible("Bacheca", in: app)
        tapButton("Aggiungi", in: app)
        assertVisible("Nuova nota", in: app)
        dismissSheet(in: app)
        app.terminate()

        app = launchApp(on: "Altro")
        assertVisible("Altro", in: app)
        tapButton("Compiti", in: app)
        assertVisible("Compiti", in: app)
        app.terminate()

        app = launchApp(on: "Membri")
        assertVisible("Membri", in: app)
        tapButton("Invita membro", in: app)
        assertVisible("Invita membro", in: app)
        dismissSheet(in: app)
        app.terminate()
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }

    @MainActor
    private func launchApp(on tab: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestingSkipOnboarding", "-uiTestingTab", tab]
        app.launch()
        return app
    }

    @MainActor
    private func assertVisible(_ text: String, in app: XCUIApplication, timeout: TimeInterval = 4) {
        let staticText = app.staticTexts[text]
        let button = app.buttons[text]
        let navBar = app.navigationBars[text]
        XCTAssertTrue(
            staticText.waitForExistence(timeout: timeout) || button.waitForExistence(timeout: 0.2) || navBar.waitForExistence(timeout: 0.2),
            "Expected visible text: \(text)"
        )
    }

    private func currentMonthTitle() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.dateFormat = "LLLL yyyy"
        let value = formatter.string(from: Date())
        return value.prefix(1).uppercased() + value.dropFirst()
    }

    @MainActor
    private func tapButton(_ label: String, in app: XCUIApplication) {
        let predicate = NSPredicate(format: "label == %@", label)
        var button = firstHittableButton(matching: predicate, in: app)
        if button == nil {
            app.swipeUp()
            button = firstHittableButton(matching: predicate, in: app)
        }
        guard let button else {
            XCTFail("Missing or hidden button: \(label)")
            return
        }
        button.tap()
    }

    @MainActor
    private func tapButtonContaining(_ text: String, in app: XCUIApplication) {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        var button = firstHittableButton(matching: predicate, in: app)
        if button == nil {
            app.swipeUp()
            button = firstHittableButton(matching: predicate, in: app)
        }
        guard let button else {
            XCTFail("Missing or hidden button containing: \(text)")
            return
        }
        button.tap()
    }

    @MainActor
    private func firstHittableButton(matching predicate: NSPredicate, in app: XCUIApplication) -> XCUIElement? {
        let query = app.buttons.matching(predicate)
        _ = query.firstMatch.waitForExistence(timeout: 4)
        for index in 0..<query.count {
            let candidate = query.element(boundBy: index)
            if candidate.exists && candidate.isHittable {
                return candidate
            }
        }
        return nil
    }

    @MainActor
    private func tapTab(_ label: String, in app: XCUIApplication) {
        for _ in 0..<8 {
            let predicate = NSPredicate(format: "label CONTAINS %@", label)
            let button = app.buttons.matching(predicate).firstMatch
            if button.exists && button.isHittable {
                button.tap()
                return
            }
            let text = app.staticTexts.matching(predicate).firstMatch
            if text.exists && text.isHittable {
                text.tap()
                return
            }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.94))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.16, dy: 0.94))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTFail("Could not reach tab: \(label)")
    }

    @MainActor
    private func dismissSheet(in app: XCUIApplication) {
        if app.buttons["Annulla"].waitForExistence(timeout: 1) {
            app.buttons["Annulla"].tap()
            return
        }
        if app.buttons["Fine"].waitForExistence(timeout: 1) {
            app.buttons["Fine"].tap()
            return
        }
        app.swipeDown()
    }
}
