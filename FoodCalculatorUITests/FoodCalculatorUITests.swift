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
        app.buttons["Дневник"].tap()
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
        app.buttons["Рецепты"].tap()
        let recipe = app.staticTexts["Овсянка с бананом"]
        XCTAssertTrue(recipe.waitForExistence(timeout: 5))

        recipe.swipeLeft()
        let deleteButton = app.buttons["Удалить"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 2))
        deleteButton.tap()

        XCTAssertTrue(recipe.waitForNonExistence(timeout: 3))
    }

    func testScreensTour() {
        // Стартовая вкладка — «Ассистент» (голос и камера).
        XCTAssertTrue(app.buttons["Сказать, что съел"].waitForExistence(timeout: 5))
        snapshot("00-assistant")
        app.buttons["Дневник"].tap()
        XCTAssertTrue(app.staticTexts["Овсянка с бананом"].waitForExistence(timeout: 5))
        snapshot("01-diary")

        // Быстрое добавление: круглый «+» справа снизу, по умолчанию — порции.
        app.buttons["Быстро добавить"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Что съел"].waitForExistence(timeout: 3))
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Обед: рис с курицей")).firstMatch.tap()
        XCTAssertTrue(app.buttons["½"].waitForExistence(timeout: 3))
        app.buttons["½"].tap()
        XCTAssertTrue(app.staticTexts["Итого · 200 г"].exists)
        snapshot("03-quick-add-portions")

        app.buttons["Граммы"].tap()
        let gramsField = app.textFields["gramsField"]
        XCTAssertTrue(gramsField.waitForExistence(timeout: 3))
        XCTAssertEqual(gramsField.value as? String, "200")
        snapshot("04-quick-add-grams")
        app.buttons["Порции"].tap()
        app.navigationBars["Что съел"].buttons["Добавить"].tap()
        XCTAssertEqual(app.staticTexts.matching(identifier: "Обед: рис с курицей").count, 2)

        // Прогресс.
        app.buttons["Прогресс"].tap()
        XCTAssertTrue(app.buttons["Изменить цель"].waitForExistence(timeout: 3))
        snapshot("05-progress")
        app.swipeUp()
        snapshot("05b-progress-log")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Вчера")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Вчера"].waitForExistence(timeout: 3))
        snapshot("06-progress-day-log")
        app.navigationBars["Вчера"].buttons.firstMatch.tap()

        app.buttons["Изменить цель"].tap()
        XCTAssertTrue(app.navigationBars["Цель"].waitForExistence(timeout: 3))
        snapshot("07-goal")
        app.navigationBars["Цель"].buttons["Отмена"].tap()

        // Рецепты.
        app.buttons["Рецепты"].tap()
        XCTAssertTrue(app.staticTexts["Мои рецепты"].waitForExistence(timeout: 3) || app.staticTexts["МОИ РЕЦЕПТЫ"].exists)
        snapshot("08-recipes")

        app.staticTexts["Обед: рис с курицей"].tap()
        XCTAssertTrue(app.buttons["Добавить продукт"].waitForExistence(timeout: 3))
        snapshot("09-recipe-editor")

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
        snapshot("10-new-product")
        app.navigationBars["Новый продукт"].buttons["Сохранить"].tap()

        XCTAssertTrue(app.staticTexts["Гречка"].waitForExistence(timeout: 3))
    }

    func testRemovingGoalShowsSetGoalButton() {
        app.buttons["Прогресс"].tap()
        app.buttons["Изменить цель"].tap()
        app.buttons["Убрать цель"].tap()
        XCTAssertTrue(app.buttons["Задать цель на день"].waitForExistence(timeout: 3))

        app.buttons["Дневник"].tap()
        XCTAssertTrue(app.buttons["Задать цель на день"].waitForExistence(timeout: 3))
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
