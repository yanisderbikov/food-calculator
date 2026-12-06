import XCTest

final class FoodCalculatorUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = [
            "-inMemoryStore", "-seedSampleData",
            "-AppleLanguages", "(ru)", "-AppleLocale", "ru_RU",
        ]
        app.launch()
    }

    func testSwipeToDeleteMealEntry() {
        let lunch = app.staticTexts["Обед: рис с курицей"]
        XCTAssertTrue(lunch.waitForExistence(timeout: 5))

        lunch.swipeLeft()
        let deleteButton = app.buttons["Удалить"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 2))
        snapshot("02-diary-swipe-delete")
        deleteButton.tap()

        XCTAssertTrue(lunch.waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Овсянка с бананом"].exists)
    }

    func testSwipeToDeleteRecipe() {
        app.tabBars.buttons["Рецепты"].tap()
        let recipe = app.staticTexts["Овсянка с бананом"]
        XCTAssertTrue(recipe.waitForExistence(timeout: 5))

        recipe.swipeLeft()
        let deleteButton = app.buttons["Удалить"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 2))
        deleteButton.tap()

        XCTAssertTrue(recipe.waitForNonExistence(timeout: 3))
    }

    func testScreensTour() {
        XCTAssertTrue(app.staticTexts["Овсянка с бананом"].waitForExistence(timeout: 5))
        snapshot("01-diary")

        // Добавить приём пищи.
        app.navigationBars.buttons["Добавить"].tap()
        app.buttons["Рецепт"].tap()
        app.buttons["Обед: рис с курицей"].tap()
        XCTAssertTrue(app.buttons["Весь рецепт — 400 г"].waitForExistence(timeout: 3))
        snapshot("03-add-meal")
        app.navigationBars["Что съел"].buttons["Добавить"].tap()
        XCTAssertEqual(app.staticTexts.matching(identifier: "Обед: рис с курицей").count, 2)

        // Рецепты.
        app.tabBars.buttons["Рецепты"].tap()
        XCTAssertTrue(app.staticTexts["Мои рецепты"].waitForExistence(timeout: 3) || app.staticTexts["МОИ РЕЦЕПТЫ"].exists)
        snapshot("04-recipes")

        app.staticTexts["Обед: рис с курицей"].tap()
        XCTAssertTrue(app.buttons["Добавить продукт"].waitForExistence(timeout: 3))
        snapshot("05-recipe-editor")

        // Новый продукт прямо из поиска.
        app.buttons["Добавить продукт"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 3))
        search.tap()
        search.typeText("Гречка")
        app.buttons["Создать «Гречка»"].tap()
        for (field, value) in [("Белки", "12,6"), ("Жиры", "3,3"), ("Углеводы", "57,1")] {
            let input = app.textFields[field]
            XCTAssertTrue(input.waitForExistence(timeout: 3))
            input.tap()
            input.typeText(value)
        }
        snapshot("06-new-product")
        app.navigationBars["Новый продукт"].buttons["Сохранить"].tap()

        XCTAssertTrue(app.staticTexts["Гречка"].waitForExistence(timeout: 3))
        snapshot("07-recipe-with-new-product")
    }

    /// Сохраняет скриншот в xcresult и, если задана `SCREENSHOT_DIR`, в папку на диске.
    private func snapshot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        if let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] {
            let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
            try? screenshot.pngRepresentation.write(to: url)
        }
    }
}
