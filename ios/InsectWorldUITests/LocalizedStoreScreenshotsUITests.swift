import XCTest

/// 欧美日商店页截图：同一组画面按语言各拍一遍。语言由测试运行环境的 SCREENSHOT_LANGUAGE 指定
/// （xcodebuild 用 TEST_RUNNER_SCREENSHOT_LANGUAGE=ja 传入），默认英语。
/// 只按无障碍标识导航，不依赖各语言的标题文字；iPhone 走底部标签，iPad 走侧栏。
@MainActor
final class LocalizedStoreScreenshotsUITests: XCTestCase {
    private static let locales: [String: (language: String, locale: String)] = [
        "en": ("en", "en_US"),
        "en-GB": ("en-GB", "en_GB"),
        "ja": ("ja", "ja_JP"),
        "es": ("es", "es_ES"),
        "fr": ("fr", "fr_FR"),
        "de": ("de", "de_DE"),
        "zh-Hans": ("zh-Hans", "zh_Hans_CN"),
    ]

    func testUnsupportedSystemLanguageRendersEnglishWithChineseRegion() {
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(sv-SE)", "-AppleLocale", "zh_CN",
            "-interfaceLanguage", "system", "-appearance", "paper", "-lastSpeciesID", "rhinoceros-beetle"
        ]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 10))
        let explore = app.buttons["tab-explore"]
        XCTAssertTrue(explore.waitForExistence(timeout: 5))
        XCTAssertEqual(explore.label, "Explore")
        let gallery = app.buttons["tab-gallery"]
        XCTAssertEqual(gallery.label, "Catalog")
    }

    func testCaptureLocalizedAppStoreScreenshots() {
        continueAfterFailure = false
        let key = ProcessInfo.processInfo.environment["SCREENSHOT_LANGUAGE"] ?? "en"
        guard let setting = Self.locales[key] else {
            XCTFail("Unsupported screenshot language: \(key)")
            return
        }
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(\(setting.language))", "-AppleLocale", setting.locale,
            "-interfaceLanguage", "system", "-appearance", "paper", "-lastSpeciesID", "rhinoceros-beetle"
        ]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 10))
        sleep(2)
        capture(app, "01-3d-specimen", key)

        open("gallery", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["screen-gallery"].waitForExistence(timeout: 15))
        if key == "fr" {
            XCTAssertTrue(app.staticTexts["Observation du jour"].exists || app.staticTexts["Observé aujourd’hui"].exists)
            XCTAssertTrue(app.staticTexts["Observé sur le terrain : 0 / 93 espèces"].exists)
        } else if key == "de" {
            XCTAssertTrue(app.staticTexts["Heutige Beobachtung"].exists || app.staticTexts["Heute beobachtet"].exists)
            XCTAssertTrue(app.staticTexts["Im Freien gesehen: 0 / 93 Arten"].exists)
        }
        sleep(1)
        capture(app, "02-catalog", key)

        let fieldKey = app.buttons["open-field-key"]
        XCTAssertTrue(fieldKey.waitForExistence(timeout: 15))
        fieldKey.tap()
        if ProcessInfo.processInfo.environment["SCREENSHOT_FOCUS"] != "store-first-three" {
            let firstOption = app.buttons["key-option-hard"]
            if firstOption.waitForExistence(timeout: 15) { firstOption.tap() }
        }
        sleep(1)
        capture(app, "03-what-insect-is-this", key)
        app.buttons["key-done"].tap()
        if ProcessInfo.processInfo.environment["SCREENSHOT_FOCUS"] == "store-first-three" { return }

        open("lesson", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["screen-lesson"].waitForExistence(timeout: 15))
        sleep(1)
        capture(app, "04-guided-lesson", key)

        open("ask", in: app)
        let suggestion = app.buttons["ask-suggestion-0"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 15))
        if app.windows.firstMatch.frame.height < 750 {
            // XCTest cannot reliably scroll the Duo's short display to this button.
            let field = app.textFields["ask-question"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            let prompt = suggestion.staticTexts.firstMatch.exists
                ? suggestion.staticTexts.firstMatch.label : suggestion.label
            field.tap()
            field.typeText(prompt + "\n")
        } else {
            suggestion.tap()
        }
        if let path = ProcessInfo.processInfo.environment["SCREENSHOT_OUTPUT_DIR"] {
            try? app.debugDescription.write(
                to: URL(fileURLWithPath: path).appendingPathComponent("\(key)-ask-after-submit.ax.txt"),
                atomically: true, encoding: .utf8
            )
        }
        XCTAssertTrue(app.staticTexts["ask-answer-title"].waitForExistence(timeout: 15))
        _ = app.descendants(matching: .any)["ask-ai-loading"].waitForNonExistence(timeout: 20)
        capture(app, "05-ask", key)

        open("notes", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["screen-notes"].waitForExistence(timeout: 15))
        sleep(1)
        capture(app, "06-field-notes", key)
    }

    private func open(_ destination: String, in app: XCUIApplication) {
        let tab = app.buttons["tab-\(destination)"]
        if tab.exists {
            tab.tap()
            return
        }
        let item = app.descendants(matching: .any)["sidebar-\(destination)"].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 15), "找不到 \(destination) 的入口")
        item.tap()
    }

    private func capture(_ app: XCUIApplication, _ name: String, _ language: String) {
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(language)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
        if let path = ProcessInfo.processInfo.environment["SCREENSHOT_OUTPUT_DIR"] {
            let directory = URL(fileURLWithPath: path, isDirectory: true)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? screenshot.pngRepresentation.write(to: directory.appendingPathComponent("\(language)-\(name).png"))
        }
    }
}
