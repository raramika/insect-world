import XCTest
import StoreKit
import StoreKitTest

@MainActor
final class InsectWorldUITests: XCTestCase {
    func testUnlockedExpansionSpecimensOpenMetalCanvas() async throws {
        continueAfterFailure = false
        let config = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "InsectWorld", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: config)
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        do {
            _ = try await session.buyProduct(identifier: "com.xinghebit.insectworld.catalog.lifetime")
        } catch let error as StoreKitError {
            // Recent simulators throw notEntitled from StoreKitTest itself (Apple Developer
            // Forums thread 836842); skip on that framework error, fail on anything else.
            guard case .notEntitled = error else { throw error }
            throw XCTSkip("StoreKitTest cannot simulate purchases on this simulator (StoreKitError.notEntitled)")
        }
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        for (query, id, name) in [
            ("Ephemera danica", "mayfly", "Green drake mayfly"),
            ("Lepisma saccharinum", "silverfish", "Silverfish"),
            ("Frankliniella occidentalis", "western-flower-thrips", "Western flower thrips"),
            ("Pulex irritans", "human-flea", "Human flea"),
            ("Plecoptera", "stonefly", "Stonefly"),
            ("Boreus hyemalis", "snow-scorpionfly", "Snow scorpionfly"),
            ("Trialeurodes vaporariorum", "greenhouse-whitefly", "Greenhouse whitefly"),
            ("Liposcelis", "booklouse", "Booklouse"),
            ("Archaeognatha", "bristletail", "Jumping bristletail"),
            ("Hermetia illucens", "black-soldier-fly", "Black soldier fly"),
            ("Cimex lectularius", "bedbug", "Common bed bug"),
            ("Halyomorpha halys", "brown-marmorated-stink-bug", "Brown marmorated stink bug"),
            ("Nepa apiculata", "oval-water-scorpion", "Oval water scorpion"),
            ("Pterophorus pentadactyla", "white-plume-moth", "White plume moth"),
            ("Trachelophorus giraffa", "giraffe-weevil", "Giraffe weevil"),
            ("Glenurus gratus", "marked-antlion", "Marked antlion"),
            ("Pyrrhocoris apterus", "firebug", "Firebug"),
            ("Bombylius major", "dark-edged-bee-fly", "Dark-edged bee-fly"),
            ("Lucanus cervus", "european-stag-beetle", "European stag beetle"),
            ("Aglais io", "european-peacock", "European peacock"),
            ("Calopteryx splendens", "banded-demoiselle", "Banded demoiselle"),
            ("Rhynocoris iracundus", "red-assassin-bug", "Red assassin bug"),
            ("Harmonia axyridis", "asian-lady-beetle", "Asian lady beetle"),
            ("Cercopis vulnerata", "red-and-black-froghopper", "Red-and-black froghopper"),
            ("Panorpa communis", "common-scorpionfly", "Common scorpionfly"),
            ("Vespa crabro", "european-hornet", "European hornet"),
            ("Mantis religiosa", "european-mantis", "European mantis"),
            ("Rosalia alpina", "rosalia-longicorn", "Rosalia longicorn"),
            ("Notonecta glauca", "common-backswimmer", "Common backswimmer"),
            ("Acherontia atropos", "deaths-head-hawkmoth", "Death’s-head hawkmoth")
        ] {
            app.launch()
            navigate(to: "gallery", in: app)
            let search = catalogSearchField(in: app)
            search.tap()
            search.typeText(query)
            XCTAssertEqual(search.value as? String, query, "Search entry for \(id)")
            let specimen = app.buttons["species-\(id)"]
            XCTAssertTrue(specimen.waitForExistence(timeout: 5))
            specimen.tap()
            XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 5))
            XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))
            capture(app, named: "Expansion-\(id)")
        }
    }

    func testCaptureChineseAppStoreScreenshots() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
                              // Trial used up: the Ask screen shows the offline answer and the
                              // AI Pro prompt instead of the consent sheet or a live AI request.
                              "-aiTrialRemaining.v1", "0"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 8))

        capture(app, named: "01-3d-observation")

        navigate(to: "gallery", in: app)
        // 首屏 Metal 标本刚建好时切页偶尔超过 3 秒（全量跑时实测一次 3.04s 超时）
        XCTAssertTrue(app.navigationBars["图鉴"].waitForExistence(timeout: 6))
        capture(app, named: "02-catalog-search")

        app.buttons["species-monarch-butterfly"].tap()
        XCTAssertTrue(app.navigationBars["帝王蝶"].waitForExistence(timeout: 3))
        navigate(to: "lesson", in: app)
        XCTAssertTrue(app.navigationBars["讲解"].waitForExistence(timeout: 3))
        capture(app, named: "03-guided-lesson")

        navigate(to: "ask", in: app)
        let suggestion = app.buttons["ask-suggestion-0"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 3))
        suggestion.tap()
        XCTAssertTrue(app.staticTexts["ask-answer-title"].waitForExistence(timeout: 4))
        _ = app.descendants(matching: .any)["ask-ai-loading"].waitForNonExistence(timeout: 20)
        capture(app, named: "04-ai-explanation")

        navigate(to: "notes", in: app)
        XCTAssertTrue(app.navigationBars["笔记"].waitForExistence(timeout: 3))
        capture(app, named: "05-field-notes")
    }

    func testMuseumThemeCanBeSelectedWithoutLosingTheMetalCanvas() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        // 无论测试开始时记住了哪个主题，先归一到纸本，再验证切回博物馆之夜。
        if app.buttons["纸感图鉴"].exists {
            app.buttons["纸感图鉴"].tap()
        }
        app.buttons["博物馆之夜"].tap()
        XCTAssertTrue(app.buttons["纸感图鉴"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.otherElements["metal-canvas"].exists)
    }

    func testPaperThemeCanBeSelected() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        if app.buttons["纸感图鉴"].exists {
            app.buttons["纸感图鉴"].tap()
        }
        XCTAssertTrue(app.buttons["博物馆之夜"].waitForExistence(timeout: 2))
    }

    func testGallerySearchesByPinyinInitials() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "gallery", in: app)
        let search = catalogSearchField(in: app)
        search.tap()
        search.typeText("sm")
        XCTAssertTrue(app.buttons["species-water-strider"].waitForExistence(timeout: 3))
    }

    func testExpansionSpecimensAreSearchableAndOpenLifetimePaywall() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        navigate(to: "gallery", in: app)
        let search = catalogSearchField(in: app)
        for (query, id) in [("Ephemera danica", "mayfly"), ("Lepisma saccharinum", "silverfish"), ("Frankliniella occidentalis", "western-flower-thrips")] {
            search.tap()
            search.typeText(query)
            let result = app.buttons["species-\(id)"]
            XCTAssertTrue(result.waitForExistence(timeout: 5))
            if id == "western-flower-thrips" {
                result.tap()
                let specimen = app.staticTexts["purchase-locked-specimen"]
                XCTAssertTrue(specimen.waitForExistence(timeout: 5))
                XCTAssertEqual(specimen.label, "Western flower thrips")
                XCTAssertTrue(app.buttons["purchase-com.xinghebit.insectworld.catalog.lifetime"].waitForExistence(timeout: 8))
            } else {
                search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: query.count))
            }
        }
    }

    func testGalleryCanFilterByTaxonomicOrder() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        app.buttons["tab-gallery"].tap()
        XCTAssertTrue(app.navigationBars["图鉴"].waitForExistence(timeout: 3))
        app.buttons["gallery-order-filter"].tap()
        app.buttons["鞘翅目"].tap()
        XCTAssertTrue(app.staticTexts["鞘翅目"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["species-rhinoceros-beetle"].exists)
    }

    func testQuestionAnswerSearchesCatalogAndOpensTheSpecimen() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "ask", in: app)
        XCTAssertTrue(app.navigationBars["问答"].waitForExistence(timeout: 3))
        let migrationSuggestion = app.buttons["ask-suggestion-0"]
        XCTAssertTrue(migrationSuggestion.waitForExistence(timeout: 3))
        migrationSuggestion.tap()
        XCTAssertTrue(app.staticTexts["ask-answer-title"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "墨西哥")).firstMatch.waitForExistence(timeout: 2))
        app.buttons["ask-open-species"].tap()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.navigationBars["帝王蝶"].exists)
    }

    func testOfflineAnswerOffersAIProWhenNotSubscribed() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-aiTrialRemaining.v1", "0"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 8))

        navigate(to: "ask", in: app)
        let suggestion = app.buttons["ask-suggestion-0"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 3))
        suggestion.tap()
        XCTAssertTrue(app.descendants(matching: .any)["ask-offline-fallback"].waitForExistence(timeout: 5))
        // 未订阅且免费试用已用完：照常给离线回答，并在下方提供 AI Pro 入口
        XCTAssertTrue(app.buttons["ask-show-ai-paywall"].waitForExistence(timeout: 3))
    }

    func testPaywallOffersLifetimeCatalogAndAIProSubscriptions() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 8))

        navigate(to: "gallery", in: app)
        let lockedSpecies = app.buttons["species-ant"]
        XCTAssertTrue(lockedSpecies.waitForExistence(timeout: 3))
        lockedSpecies.tap()

        XCTAssertTrue(app.navigationBars["Insect World Membership"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["purchase-com.xinghebit.insectworld.catalog.lifetime"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["purchase-one-time-disclosure"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["purchase-com.xinghebit.insectworld.ai.monthly"].exists, "catalog tab lists only the lifetime unlock")

        // AI Pro：两档自动续订、续订说明，以及审核要求的隐私政策与服务条款链接
        let picker = app.segmentedControls["purchase-category-picker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 2))
        picker.buttons["AI Pro"].tap()
        XCTAssertTrue(app.buttons["purchase-com.xinghebit.insectworld.ai.monthly"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["purchase-com.xinghebit.insectworld.ai.yearly"].exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "auto-renewable")).firstMatch.exists)
        XCTAssertTrue(app.descendants(matching: .any)["purchase-privacy-policy"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["purchase-terms-of-use"].exists)
    }

    func testEnglishSystemLanguageLoadsEnglishCatalogAndQuestionSuggestions() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "gallery", in: app)
        XCTAssertTrue(app.navigationBars["Catalog"].waitForExistence(timeout: 3))
        app.buttons["gallery-order-filter"].tap()
        XCTAssertTrue(app.buttons["Coleoptera"].waitForExistence(timeout: 3))
        app.buttons["Coleoptera"].tap()
        XCTAssertTrue(app.staticTexts["Coleoptera"].waitForExistence(timeout: 3))
        app.buttons["Clear"].tap()
        let search = catalogSearchField(in: app)
        search.tap()
        search.typeText("monarch")
        let monarch = app.buttons["species-monarch-butterfly"]
        XCTAssertTrue(monarch.waitForExistence(timeout: 3))
        monarch.tap()
        XCTAssertTrue(app.navigationBars["Monarch Butterfly"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Tools"].waitForExistence(timeout: 3))
        app.buttons["Tools"].tap()
        XCTAssertTrue(app.navigationBars["Observation tools"].waitForExistence(timeout: 3))
        app.buttons["Compare specimens"].tap()
        XCTAssertTrue(app.navigationBars["Comparison workbench"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.otherElements["compare-current-metal"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.otherElements["compare-candidate-metal"].exists)
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 3))

        navigate(to: "ask", in: app)
        XCTAssertTrue(app.navigationBars["Ask"].waitForExistence(timeout: 3))
        let suggestion = app.buttons["ask-suggestion-0"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 3))
        XCTAssertEqual(suggestion.label, "Where does the monarch butterfly migrate?")
        suggestion.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Mexico")).firstMatch.waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Sources"].exists)

        navigate(to: "lesson", in: app)
        XCTAssertTrue(app.navigationBars["Learn"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["lesson-motion-tour"].label, "Start motion tour")
    }

    func testJapaneseSystemLanguageLoadsJapaneseCatalogAndNavigation() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(ja)",
            "-AppleLocale", "ja_JP",
            "-interfaceLanguage", "system"
        ]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 8))

        navigate(to: "gallery", in: app)
        XCTAssertTrue(app.navigationBars["図鑑"].waitForExistence(timeout: 3))
        let rhinocerosBeetle = app.buttons["species-rhinoceros-beetle"]
        XCTAssertTrue(rhinocerosBeetle.waitForExistence(timeout: 3))
        XCTAssertTrue(rhinocerosBeetle.label.contains("カブトムシ"))
        rhinocerosBeetle.tap()
        XCTAssertTrue(app.navigationBars["カブトムシ"].waitForExistence(timeout: 3))

        navigate(to: "ask", in: app)
        XCTAssertTrue(app.navigationBars["質問"].waitForExistence(timeout: 3))
        let suggestion = app.buttons["ask-suggestion-0"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 3))
        XCTAssertTrue(suggestion.label.contains("オオカバマダラ"))
        capture(app, named: "ja-catalog-and-ask")
    }

    func testArabicSystemLanguageLoadsArabicCatalogInRightToLeftLayout() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(ar)",
            "-AppleLocale", "ar_SA",
            "-interfaceLanguage", "system"
        ]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 8))

        navigate(to: "gallery", in: app)
        XCTAssertTrue(app.navigationBars["الكتالوج"].waitForExistence(timeout: 3))
        let rhinocerosBeetle = app.buttons["species-rhinoceros-beetle"]
        XCTAssertTrue(rhinocerosBeetle.waitForExistence(timeout: 3))
        XCTAssertTrue(rhinocerosBeetle.label.contains("خنفساء وحيد القرن"))
        rhinocerosBeetle.tap()
        XCTAssertTrue(app.navigationBars["خنفساء وحيد القرن"].waitForExistence(timeout: 3))

        navigate(to: "ask", in: app)
        XCTAssertTrue(app.navigationBars["أسئلة"].waitForExistence(timeout: 3))
        let suggestion = app.buttons["ask-suggestion-0"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 3))
        XCTAssertTrue(suggestion.label.contains("الفراشة الملكية"))
        capture(app, named: "ar-rtl-catalog-and-ask")
    }

    func testEnglishNotesAndAboutUseEnglishLabels() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "notes", in: app)
        XCTAssertTrue(app.navigationBars["Notes"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Learning progress"].exists)
        XCTAssertTrue(app.staticTexts["Field notes"].exists)
        app.swipeUp()
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["export-learning-profile"].exists)
        app.buttons["About"].tap()
        XCTAssertTrue(app.navigationBars["About"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Privacy"].exists)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Notes"].waitForExistence(timeout: 3))
    }

    func testInspectablePartCanBeSelectedFromEnglishTools() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "gallery", in: app)
        let rhinocerosBeetle = app.buttons["species-rhinoceros-beetle"]
        XCTAssertTrue(rhinocerosBeetle.waitForExistence(timeout: 3))
        rhinocerosBeetle.tap()
        XCTAssertTrue(app.buttons["Tools"].waitForExistence(timeout: 3))
        app.buttons["Tools"].tap()
        XCTAssertTrue(app.staticTexts["Inspectable parts"].waitForExistence(timeout: 3))
        app.swipeUp()
        let headHorn = app.buttons["inspection-hotspot-rhinoceros-beetle-horn"]
        XCTAssertTrue(headHorn.waitForExistence(timeout: 3))
        headHorn.tap()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Head horn (cephalic horn)"].waitForExistence(timeout: 3))
    }

    func testEnglishRelatedCatalogSpeciesCanOpenInObservationDesk() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "gallery", in: app)
        let honeyBee = app.buttons["species-honeybee"]
        XCTAssertTrue(honeyBee.waitForExistence(timeout: 3))
        scrollAboveTabBar(honeyBee, in: app)
        honeyBee.tap()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))
        app.swipeUp()
        app.swipeUp()
        app.swipeUp()
        app.swipeUp()
        let bumblebee = app.buttons["related-species-bumblebee"]
        XCTAssertTrue(bumblebee.waitForExistence(timeout: 3))
        bumblebee.tap()
        XCTAssertTrue(app.navigationBars["Bumblebee"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.otherElements["metal-canvas"].exists)
    }

    func testEnglishCuratedPhotoReferenceIsAvailableForRhinocerosBeetle() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "gallery", in: app)
        app.buttons["species-rhinoceros-beetle"].tap()
        for _ in 0..<4 { app.swipeUp() }
        let photoReference = app.descendants(matching: .any)["open-inaturalist"]
        XCTAssertTrue(photoReference.waitForExistence(timeout: 3))
        XCTAssertEqual(photoReference.label, "See real photos on iNaturalist")
    }

    func testEnglishPrivacyPolicyExplainsOnDevicePhotosAndExternalLinks() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        app.buttons["about-button"].tap()
        let privacy = app.buttons["privacy-policy"]
        // iPhone Duo 外屏只有 678pt 高，入口在首屏以下
        XCTAssertTrue(app.navigationBars["About"].waitForExistence(timeout: 3))
        for _ in 0..<4 where !(privacy.exists && privacy.isHittable) { app.swipeUp() }
        XCTAssertTrue(privacy.waitForExistence(timeout: 3))
        privacy.tap()
        XCTAssertTrue(app.navigationBars["Privacy policy"].waitForExistence(timeout: 3))
        let keptOnDevice = app.staticTexts["Content kept on your device"]
        for _ in 0..<2 where !keptOnDevice.exists { app.swipeUp() }
        XCTAssertTrue(keptOnDevice.exists)
        let externalWebsites = app.staticTexts["External websites"]
        for _ in 0..<3 where !externalWebsites.exists { app.swipeUp() }
        XCTAssertTrue(externalWebsites.exists)
        let onlinePolicy = app.descendants(matching: .any)["online-privacy-policy"]
        for _ in 0..<2 where !onlinePolicy.exists { app.swipeUp() }
        XCTAssertTrue(onlinePolicy.exists)

        // iPhone Duo 外屏把导航栏按钮挪到右侧竖条里，不在 navigationBars 之下；按返回键的标识找
        let back = app.buttons["BackButton"]
        if back.exists { back.tap() } else { app.navigationBars.buttons.element(boundBy: 0).tap() }
        let onlineSupport = app.descendants(matching: .any)["online-support"]
        for _ in 0..<3 where !onlineSupport.exists { app.swipeUp() }
        XCTAssertTrue(onlineSupport.exists)
    }

    func testCurrentSpecimenCanOpenASeededQuestion() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        app.buttons["tab-gallery"].tap()
        XCTAssertTrue(app.buttons["species-monarch-butterfly"].waitForExistence(timeout: 3))
        app.buttons["species-monarch-butterfly"].tap()
        XCTAssertTrue(app.navigationBars["帝王蝶"].waitForExistence(timeout: 3))
        app.buttons["specimen-actions"].tap()
        app.buttons["ask-current-specimen"].tap()
        XCTAssertTrue(app.navigationBars["问答"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["ask-answer-title"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["ask-answer-title"].label == "帝王蝶")
    }

    func testLessonRecordsQuizProgress() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        app.buttons["tab-gallery"].tap()
        app.buttons["species-monarch-butterfly"].tap()
        navigate(to: "lesson", in: app)
        XCTAssertTrue(app.navigationBars["讲解"].waitForExistence(timeout: 3))
        let correctAnswer = app.buttons["警告天敌体内积蓄的毒素"]
        XCTAssertTrue(correctAnswer.waitForExistence(timeout: 3))
        correctAnswer.tap()
        XCTAssertTrue(app.staticTexts["lesson-progress"].label.contains("1 / 2"))
    }

    func testLessonCanStartTheMotionTour() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "lesson", in: app)
        let tour = app.buttons["lesson-motion-tour"]
        XCTAssertTrue(tour.waitForExistence(timeout: 3))
        tour.tap()
        XCTAssertEqual(tour.label, "停止动态导览")
        XCTAssertTrue(app.staticTexts["lesson-motion-status"].waitForExistence(timeout: 3))
    }

    func testWrongQuizCanOpenAContextualExplanation() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "gallery", in: app)
        app.buttons["species-monarch-butterfly"].tap()
        navigate(to: "lesson", in: app)
        let wrongAnswer = app.buttons["吸引同类远距离识别群体"]
        XCTAssertTrue(wrongAnswer.waitForExistence(timeout: 3))
        wrongAnswer.tap()
        let review = app.buttons["让问虫讲解这道题"]
        XCTAssertTrue(review.waitForExistence(timeout: 3))
        app.scrollViews["screen-lesson"].swipeUp()
        review.tap()
        XCTAssertTrue(app.navigationBars["问答"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "这题的关键")).firstMatch.waitForExistence(timeout: 3))
    }

    func testLearningReviewReturnsToTheMissedQuizQuestion() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "gallery", in: app)
        app.buttons["species-monarch-butterfly"].tap()
        navigate(to: "lesson", in: app)
        let wrongAnswer = app.buttons["吸引同类远距离识别群体"]
        XCTAssertTrue(wrongAnswer.waitForExistence(timeout: 3))
        wrongAnswer.tap()
        navigate(to: "notes", in: app)
        let review = app.buttons["learning-review"]
        XCTAssertTrue(review.waitForExistence(timeout: 3))
        review.tap()
        XCTAssertTrue(app.navigationBars["讲解"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.descendants(matching: .any)["lesson-review-focus"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.descendants(matching: .any)["lesson-quiz-帝王蝶翅膀鲜艳的橙黑配色，最主要的作用是什么？"].exists)
    }

    func testUnknownQuestionExplainsTheOfflineBoundaryAndContinuesInCatalog() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "ask", in: app)
        let question = app.textFields["ask-question"]
        XCTAssertTrue(question.waitForExistence(timeout: 3))
        question.tap()
        question.typeText("xyzzq")
        app.buttons["ask-submit"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["ask-no-answer"].waitForExistence(timeout: 3))
        app.buttons["ask-search-catalog"].tap()
        XCTAssertTrue(app.navigationBars["Catalog"].waitForExistence(timeout: 3))
        // 搜索框在窄屏上会被系统收成按钮，所以搜索词另在列表顶部显示，并能一键清除
        let activeSearch = app.descendants(matching: .any)["gallery-active-search"]
        XCTAssertTrue(activeSearch.waitForExistence(timeout: 3))
        XCTAssertTrue(activeSearch.label.contains("xyzzq"))
        if app.searchFields.firstMatch.exists {
            XCTAssertEqual(app.searchFields.firstMatch.value as? String, "xyzzq")
        }
        app.buttons["gallery-clear-search"].tap()
        XCTAssertFalse(activeSearch.waitForExistence(timeout: 1))
        XCTAssertTrue(app.buttons["species-rhinoceros-beetle"].waitForExistence(timeout: 3))
    }

    func testNotesShowsLearningOverview() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        app.buttons["tab-notes"].tap()
        XCTAssertTrue(app.navigationBars["笔记"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["学习足迹"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["已答题"].exists)
        XCTAssertTrue(app.staticTexts["已掌握"].exists)
        app.swipeUp()
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["export-learning-profile"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["add-field-photo"].exists)
    }

    func testObservationTemplateMenuIsAvailable() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "notes", in: app)
        let menu = app.buttons["note-template-menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 3))
        XCTAssertEqual(menu.label, "插入观察模板")
    }

    func testDailyObservationOpensItsFreeSpecimen() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        navigate(to: "gallery", in: app)
        let dailyObservation = app.buttons["daily-observation"]
        XCTAssertTrue(dailyObservation.waitForExistence(timeout: 3))
        dailyObservation.tap()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["tab-explore"].exists)
    }

    func testFavoriteCanBeFilteredInTheGallery() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        app.buttons["tab-gallery"].tap()
        app.buttons["species-monarch-butterfly"].tap()
        app.buttons["specimen-actions"].tap()
        XCTAssertTrue(app.buttons["favorite-current-specimen"].waitForExistence(timeout: 3))
        if app.buttons["收藏标本"].exists {
            app.buttons["favorite-current-specimen"].tap()
        } else {
            app.buttons["favorite-current-specimen"].tap()
            app.buttons["specimen-actions"].tap()
            app.buttons["favorite-current-specimen"].tap()
        }
        app.buttons["tab-gallery"].tap()
        XCTAssertTrue(app.navigationBars["图鉴"].waitForExistence(timeout: 3))
        app.buttons["gallery-favorites-filter"].tap()
        XCTAssertTrue(app.buttons["species-monarch-butterfly"].waitForExistence(timeout: 3))
    }

    func testCompareWorkbenchPresentsBeforeChangingTheObservedSpecies() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        app.buttons["工具"].tap()
        XCTAssertTrue(app.navigationBars["观察工具"].waitForExistence(timeout: 3))
        app.buttons["对比物种"].tap()
        XCTAssertTrue(app.navigationBars["对比工作台"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.scrollViews["comparison-workbench"].exists)
        XCTAssertTrue(app.otherElements["compare-current-metal"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.otherElements["compare-candidate-metal"].exists)
        let syncCamera = app.switches["comparison-sync-camera"]
        XCTAssertTrue(syncCamera.waitForExistence(timeout: 2))
        XCTAssertEqual(syncCamera.value as? String, "1")
        syncCamera.tap()
        XCTAssertEqual(syncCamera.value as? String, "0")

        app.buttons["取消"].tap()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 3))
    }

    func testPrimaryNativeDestinationsAndMetalReturnPath() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 5))

        let appearance = app.buttons["appearance-toggle"]
        if appearance.label == "纸感图鉴" { appearance.tap() }
        XCTAssertEqual(appearance.label, "博物馆之夜")
        appearance.tap()
        XCTAssertEqual(appearance.label, "纸感图鉴")

        navigate(to: "gallery", in: app)
        XCTAssertTrue(app.navigationBars["图鉴"].waitForExistence(timeout: 3))
        app.buttons["species-monarch-butterfly"].tap()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.navigationBars["帝王蝶"].waitForExistence(timeout: 3))

        navigate(to: "lesson", in: app)
        XCTAssertTrue(app.navigationBars["讲解"].waitForExistence(timeout: 3))

        navigate(to: "notes", in: app)
        XCTAssertTrue(app.navigationBars["笔记"].waitForExistence(timeout: 3))
    }

    func testLoggingASightingAddsItUnderTheSpeciesAndCancelDiscards() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 8))
        navigate(to: "notes", in: app)

        let place = "测试池塘边-\(Int.random(in: 1000...9999))"
        let add = app.buttons["add-sighting"]
        for _ in 0..<4 where !add.isHittable { app.swipeUp() }
        XCTAssertTrue(add.waitForExistence(timeout: 3))

        // 取消：什么都不留下
        add.tap()
        let placeField = app.textFields["sighting-place"]
        XCTAssertTrue(placeField.waitForExistence(timeout: 3))
        placeField.tap()
        placeField.typeText("不该被保存")
        app.buttons["sighting-cancel"].tap()
        XCTAssertFalse(app.staticTexts["不该被保存"].waitForExistence(timeout: 1))

        // 保存：列表里出现这条观察
        add.tap()
        XCTAssertTrue(placeField.waitForExistence(timeout: 3))
        placeField.tap()
        placeField.typeText(place)
        app.buttons["sighting-save"].tap()
        XCTAssertTrue(app.staticTexts[place].waitForExistence(timeout: 3))

        // 再删掉，避免影响其他测试
        app.staticTexts[place].tap()
        let delete = app.buttons["sighting-delete"]
        for _ in 0..<3 where !delete.isHittable { app.swipeUp() }
        delete.tap()
        let confirm = app.buttons["删除"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        confirm.tap()
        XCTAssertFalse(app.staticTexts[place].waitForExistence(timeout: 2))
    }

    func testFieldKeyNarrowsDownToALadybird() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        XCTAssertTrue(app.otherElements["metal-canvas"].waitForExistence(timeout: 8))
        navigate(to: "gallery", in: app)
        let entry = app.buttons["open-field-key"]
        XCTAssertTrue(entry.waitForExistence(timeout: 3))
        entry.tap()

        // 按七星瓢虫作答：每一步回答当前题目里属于瓢虫的那个选项，跳过拿不准的
        let ladybird: [String: String] = [
            "wings": "hard", "size": "tiny", "antenna": "clubbed", "mouth": "chewing", "special": "warning",
        ]
        XCTAssertTrue(app.staticTexts["key-question"].waitForExistence(timeout: 3))
        for _ in 0..<6 {
            guard app.staticTexts["key-question"].exists else { break }
            let answered = ladybird.values.contains { value in
                let option = app.buttons["key-option-\(value)"]
                guard option.exists else { return false }
                option.tap()
                return true
            }
            if !answered { app.buttons["key-skip"].tap() }
        }
        XCTAssertTrue(app.buttons["key-candidate-ladybird"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.staticTexts["key-question"].exists, "the key should have finished")
    }

    /// 图鉴顶部有收集册与检索表卡片，网格落在首屏之下。整页 swipeUp 一次滚太多，卡片常停在
    /// 悬浮标签栏下面：isHittable 仍为真，点下去却落在标签栏上。每次小幅拖动，直到它完整露出。
    private func scrollAboveTabBar(_ element: XCUIElement, in app: XCUIApplication) {
        let tabBarTop = app.buttons["tab-gallery"].exists ? app.buttons["tab-gallery"].frame.minY - 8 : app.frame.maxY
        for _ in 0..<12 where element.frame.maxY > tabBarTop || element.frame.minY < 120 {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            let distance: CGFloat = element.frame.maxY > tabBarTop ? -220 : 220
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: distance)))
        }
    }

    /// 图鉴的搜索框。窄屏（如 iPhone Duo 外屏）上系统把它收成一个放大镜按钮，先点开。
    private func catalogSearchField(in app: XCUIApplication) -> XCUIElement {
        let field = app.searchFields.firstMatch
        if !field.waitForExistence(timeout: 2) {
            let collapsed = ["Search", "搜索"].lazy.map { app.buttons[$0] }.first(where: \.exists)
            collapsed?.tap()
        }
        XCTAssertTrue(field.waitForExistence(timeout: 3), "找不到图鉴搜索框")
        return field
    }

    private func navigate(to destination: String, in app: XCUIApplication) {
        let compactTab = app.buttons["tab-\(destination)"]
        if compactTab.exists {
            compactTab.tap()
            return
        }
        let titles = [
            "gallery": ["图鉴", "Catalog", "図鑑", "도감", "Catálogo", "الكتالوج"],
            "ask": ["问答", "Ask", "質問", "질문", "Preguntar", "أسئلة"],
            "lesson": ["讲解", "Learn", "学ぶ", "학습", "Aprender", "تعلّم"],
            "notes": ["笔记", "Notes", "ノート", "노트", "Notas", "ملاحظات"]
        ]
        guard let candidates = titles[destination] else {
            XCTFail("缺少侧栏目的地 \(destination)")
            return
        }
        let sidebarItem = candidates.lazy.map { app.staticTexts[$0] }.first(where: \.exists) ?? app.staticTexts[candidates[0]]
        XCTAssertTrue(sidebarItem.waitForExistence(timeout: 3))
        sidebarItem.tap()
    }

    private func capture(_ app: XCUIApplication, named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
