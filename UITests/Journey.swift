import XCTest

final class Journey: XCTestCase {
    @MainActor func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-TesteLimpo", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        app.buttons["Explorar demonstração"].tap()
        XCTAssertTrue(app.buttons["trocar"].waitForExistence(timeout: 8))
        return app
    }
    @MainActor func input(_ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "mensagem").firstMatch
    }
    @MainActor func switchTo(_ channel: String, in app: XCUIApplication) {
        app.buttons["trocar"].tap()
        let button = app.buttons["canal-" + channel]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        if !button.isHittable { app.swipeUp() }
        button.tap()
        XCTAssertTrue(app.buttons["trocar"].waitForExistence(timeout: 5))
    }
    @MainActor func testReadingAndDraft() {
        let app = launch()
        let cover = app.buttons["Votar na capa A"]
        XCTAssertTrue(cover.waitForExistence(timeout: 5))
        cover.tap()
        input(app).tap()
        input(app).typeText("Guarda a capa")
        switchTo("mix", in: app)
        XCTAssertFalse((input(app).value as? String) == "Guarda a capa")
        switchTo("studio", in: app)
        XCTAssertEqual(input(app).value as? String, "Guarda a capa")
        XCTAssertTrue(cover.waitForExistence(timeout: 5))
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.buttons["trocar"].waitForExistence(timeout: 5))
        XCTAssertEqual(input(app).value as? String, "Guarda a capa")
    }
    @MainActor func testKeyboardAndPost() {
        let app = launch()
        input(app).tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4))
        input(app).typeText("Vamos de onda")
        XCTAssertTrue(app.buttons["enviar"].isHittable)
        app.buttons["enviar"].tap()
        XCTAssertTrue(app.staticTexts["Vamos de onda"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["enviar"].isEnabled)
    }
    @MainActor func testSearch() {
        let app = launch()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let search = app.textFields["busca"]
        search.tap()
        search.typeText("baixo separado")
        let result = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'baixo separado'")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
        XCTAssertTrue(app.buttons["trocar"].waitForExistence(timeout: 5))
    }
    @MainActor func testTheme() {
        let app = launch()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["perfil"].tap()
        app.buttons["tema"].tap()
        app.buttons["OLED"].tap()
        XCTAssertTrue(app.buttons["tema"].exists)
        app.buttons["Fechar"].tap()
        app.buttons["perfil"].tap()
        XCTAssertTrue(app.buttons["tema"].waitForExistence(timeout: 4))
        XCTAssertTrue(
            (app.buttons["tema"].value as? String) == "OLED" || app.buttons["tema"].label.contains("OLED"))
    }
}
