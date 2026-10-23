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
    ]

    func testCaptureLocalizedAppStoreScreenshots() {
        continueAfterFailure = false
        let key = ProcessInfo.processInfo.environment["SCREENSHOT_LANGUAGE"] ?? "en"
        let setting = Self.locales[key] ?? Self.locales["en"]!
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(setting.language))", "-AppleLocale", setting.locale]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 10))
        sleep(2)
        capture(app, "01-3d-specimen", key)

        open("gallery", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["screen-gallery"].waitForExistence(timeout: 15))
        sleep(1)
        capture(app, "02-catalog", key)

        let fieldKey = app.buttons["open-field-key"]
        XCTAssertTrue(fieldKey.waitForExistence(timeout: 15))
        fieldKey.tap()
        let firstOption = app.buttons["key-option-hard"]
        if firstOption.waitForExistence(timeout: 15) { firstOption.tap() }
        sleep(1)
        capture(app, "03-what-insect-is-this", key)
        app.buttons["key-done"].tap()

        open("lesson", in: app)
        XCTAssertTrue(app.descendants(matching: .any)["screen-lesson"].waitForExistence(timeout: 15))
        sleep(1)
        capture(app, "04-guided-lesson", key)

        open("ask", in: app)
        let suggestion = app.buttons["ask-suggestion-0"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 15))
        suggestion.tap()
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
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "\(language)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
