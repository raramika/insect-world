import XCTest

/// iPhone Duo（折叠屏）适配检查。外屏 466×678pt 是 compact，内屏横向 951×669pt 是 regular，
/// 折叠/展开或进出后台时 horizontalSizeClass 会变。这些测试在普通 iPhone 上也能跑（全套 UI
/// 测试的一部分），但只在 Duo 的内、外屏上各跑一遍才有意义。
///
/// Duo 模拟器上有两处 XCTest 做不到的事，交给宿主机（xcodebuild 前加 TEST_RUNNER_ 前缀的环境变量）：
/// - `INSECTWORLD_HOST_BACKGROUND=1`：Home 键常送到非活动屏、应用不会真的进后台。测试打印
///   `INSECTWORLD_DUO_BACKGROUND_READY` 后，宿主机执行 `xcrun simctl launch <设备> com.apple.Preferences`
///   把应用顶到后台，再 `xcrun simctl launch <设备> com.xinghebit.insectworld` 拉回来。
/// - `INSECTWORLD_HOST_SHOTS=1`：展开时 XCTest 截的是外屏（黑屏）。每张截图前打印
///   `INSECTWORLD_DUO_SHOT <名字>` 并停 3 秒，宿主机用 `simctl io <设备> screenshot --display=3` 截内屏。
@MainActor
final class DuoAdaptationUITests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 10))
        return app
    }

    /// 逐屏截图：探索、图鉴、检索表、我的观察、问答、讲解、笔记、观察编辑器、关于。
    func testDuoTourCapturesEveryScreen() {
        continueAfterFailure = true
        let app = launch()
        let size = app.windows.firstMatch.frame.size
        let isRegular = !app.buttons["tab-gallery"].exists
        print("DUO_WINDOW \(Int(size.width))x\(Int(size.height)) regular=\(isRegular)")
        capture(app, "01-explore")

        navigate(to: "gallery", in: app)
        XCTAssertTrue(app.navigationBars["图鉴"].waitForExistence(timeout: 6))
        capture(app, "02-gallery")
        // 网格至少两列：前两张卡片在同一行。内屏侧栏不限宽时曾经只剩一列
        let tiles = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'species-'"))
        XCTAssertTrue(tiles.element(boundBy: 1).waitForExistence(timeout: 3))
        let first = tiles.element(boundBy: 0).frame, second = tiles.element(boundBy: 1).frame
        print("DUO_GRID first=\(first) second=\(second)")
        XCTAssertEqual(first.minY, second.minY, accuracy: 1, "图鉴网格只有一列")

        let key = app.buttons["open-field-key"]
        if key.waitForExistence(timeout: 3) {
            key.tap()
            XCTAssertTrue(app.staticTexts["key-question"].waitForExistence(timeout: 3))
            capture(app, "03-field-key")
            app.buttons["完成"].firstMatch.tap()
        } else {
            XCTFail("找不到检索表入口")
        }

        let journal = app.buttons["collection-card"]
        if journal.waitForExistence(timeout: 3) {
            journal.tap()
            XCTAssertTrue(app.navigationBars["我的观察"].waitForExistence(timeout: 3))
            capture(app, "04-journal")
            app.buttons["完成"].firstMatch.tap()
        } else {
            XCTFail("找不到收集册卡片")
        }

        navigate(to: "ask", in: app)
        XCTAssertTrue(app.buttons["ask-suggestion-0"].waitForExistence(timeout: 4))
        capture(app, "05-ask")

        navigate(to: "lesson", in: app)
        XCTAssertTrue(app.navigationBars["讲解"].waitForExistence(timeout: 4))
        capture(app, "06-lesson")

        navigate(to: "notes", in: app)
        XCTAssertTrue(app.navigationBars["笔记"].waitForExistence(timeout: 4))
        capture(app, "07-notes")

        let add = app.buttons["add-sighting"]
        if reveal(add, in: app) {
            add.tap()
            XCTAssertTrue(app.textFields["sighting-place"].waitForExistence(timeout: 3))
            capture(app, "08-sighting-editor")
            app.buttons["sighting-cancel"].tap()
        } else {
            print("DUO_NOTE 内屏上 XCTest 的拖动不生效，「记一次观察」在首屏以下，跳过编辑器截图")
        }

        navigate(to: "explore", in: app)
        let tools = app.buttons["工具"].firstMatch
        if tools.waitForExistence(timeout: 3) {
            tools.tap()
            sleep(1)
            capture(app, "09-tools-sheet")
        }
    }

    /// 内屏（regular）进后台时系统会短暂报 compact。根视图若按尺寸类型切换
    /// NavigationSplitView / NavigationStack，子视图连同正在编辑的观察草稿都会被销毁。
    func testSightingDraftSurvivesBackgroundRoundTrip() throws {
        continueAfterFailure = false
        let app = launch()
        navigate(to: "notes", in: app)
        XCTAssertTrue(app.navigationBars["笔记"].waitForExistence(timeout: 4))

        let add = app.buttons["add-sighting"]
        guard reveal(add, in: app) else {
            throw XCTSkip("内屏上 XCTest 的拖动不生效，够不到首屏以下的「记一次观察」；草稿的保留由单元测试与检索表往返覆盖")
        }
        add.tap()
        let place = app.textFields["sighting-place"]
        XCTAssertTrue(place.waitForExistence(timeout: 3))
        place.tap()
        let marker = "后台往返-\(Int.random(in: 1000...9999))"
        place.typeText(marker)

        backgroundRoundTrip(app)

        let survived = app.textFields["sighting-place"].waitForExistence(timeout: 3)
        capture(app, "bg-roundtrip-after")
        XCTAssertTrue(survived, "回到前台后观察编辑器消失了")
        if survived {
            XCTAssertEqual(app.textFields["sighting-place"].value as? String, marker, "草稿内容丢失")
            app.buttons["sighting-cancel"].tap()
        }
    }

    /// 同一风险的免滚动版本：检索表 sheet 与其中的 @State 作答进度挂在根视图之下。
    func testFieldKeyProgressSurvivesBackgroundRoundTrip() {
        continueAfterFailure = false
        let app = launch()
        navigate(to: "gallery", in: app)
        let entry = app.buttons["open-field-key"]
        XCTAssertTrue(entry.waitForExistence(timeout: 4))
        entry.tap()
        XCTAssertTrue(app.staticTexts["key-question"].waitForExistence(timeout: 3))
        let firstOption = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'key-option-'")).firstMatch
        XCTAssertTrue(firstOption.waitForExistence(timeout: 3))
        firstOption.tap()
        XCTAssertTrue(app.buttons["key-undo"].waitForExistence(timeout: 3), "作答后应出现「上一步」")

        backgroundRoundTrip(app)
        capture(app, "bg-field-key-after")
        XCTAssertTrue(app.staticTexts["key-question"].exists || app.buttons["key-undo"].exists, "回到前台后检索表被关掉了")
        XCTAssertTrue(app.buttons["key-undo"].exists, "回到前台后作答进度丢失")
    }

    /// 真实折叠往返：只在 INSECTWORLD_REAL_FOLD_TEST=1 时运行，需要有人在 Device Hub 里操作。
    /// 看到日志 INSECTWORLD_DUO_FOLD_READY 后点 Closed，看到 INSECTWORLD_DUO_UNFOLD_READY 后点 Open。
    func testSightingDraftSurvivesRealFoldRoundTrip() throws {
        try XCTSkipUnless(environment["INSECTWORLD_REAL_FOLD_TEST"] == "1", "需要手动折叠")
        continueAfterFailure = true
        let app = launch()
        navigate(to: "notes", in: app)
        let add = app.buttons["add-sighting"]
        XCTAssertTrue(reveal(add, in: app), "请在折叠（外屏）状态下开始这项测试")
        add.tap()
        let place = app.textFields["sighting-place"]
        XCTAssertTrue(place.waitForExistence(timeout: 3))
        place.tap()
        let marker = "折叠往返-\(Int.random(in: 1000...9999))"
        place.typeText(marker)

        for (step, ready) in [("folded", "INSECTWORLD_DUO_FOLD_READY"), ("unfolded", "INSECTWORLD_DUO_UNFOLD_READY")] {
            let before = app.windows.firstMatch.frame.size
            print(ready)
            let changed = expectation(description: "window size changes (\(step))")
            Task { @MainActor in
                for _ in 0..<120 {
                    if app.windows.firstMatch.frame.size != before { changed.fulfill(); return }
                    try? await Task.sleep(for: .milliseconds(500))
                }
            }
            wait(for: [changed], timeout: 65)
            sleep(2)
            capture(app, "fold-\(step)")
            XCTAssertTrue(app.textFields["sighting-place"].exists, "\(step) 后观察编辑器消失了")
            XCTAssertEqual(app.textFields["sighting-place"].value as? String, marker, "\(step) 后草稿丢失")
        }
    }

    /// 把首屏以下的元素滚出来。返回是否够得着（Duo 内屏上 XCTest 的拖动不生效，可能够不着）。
    @discardableResult
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp() }
        return element.waitForExistence(timeout: 2) && element.isHittable
    }

    /// 进后台再回来，并断言确实进过后台。
    private func backgroundRoundTrip(_ app: XCUIApplication) {
        let sizeBefore = app.windows.firstMatch.frame.size
        let wentBackground: Bool
        if environment["INSECTWORLD_HOST_BACKGROUND"] == "1" {
            print("INSECTWORLD_DUO_BACKGROUND_READY")
            wentBackground = app.wait(for: .runningBackground, timeout: 90)
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 90), "宿主机没有把应用拉回前台")
        } else {
            XCUIDevice.shared.press(.home)
            wentBackground = app.wait(for: .runningBackground, timeout: 6)
            sleep(1)
            app.activate()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 8))
        }
        sleep(2)
        print("DUO_BACKGROUND entered=\(wentBackground) before=\(sizeBefore) after=\(app.windows.firstMatch.frame.size)")
        XCTAssertTrue(wentBackground, "应用没有真正进入后台，本次不能证明往返")
    }

    private func navigate(to destination: String, in app: XCUIApplication) {
        let compactTab = app.buttons["tab-\(destination)"]
        if compactTab.exists {
            compactTab.tap()
            return
        }
        let titles = ["explore": "探索", "gallery": "图鉴", "ask": "问答", "lesson": "讲解", "notes": "笔记"]
        let item = app.staticTexts[titles[destination] ?? destination].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 3), "侧栏里找不到 \(destination)")
        item.tap()
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        if environment["INSECTWORLD_HOST_SHOTS"] == "1" {
            print("INSECTWORLD_DUO_SHOT \(name)")
            sleep(3)
        }
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
