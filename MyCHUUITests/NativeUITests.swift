import XCTest

final class NativeUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }
    @MainActor func testNativeTabsDemoAndCourseEditor() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-privacyAccepted","YES","-appearance","light"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["我的"].waitForExistence(timeout: 12))
        enableDemo(app)
        snapshot(app,"00-演示开关")
        XCTAssertTrue(app.staticTexts["演示模式已开启"].waitForExistence(timeout: 5))
        app.tabBars.buttons["今日"].tap()
        XCTAssertTrue(app.staticTexts["正在查看示例数据"].waitForExistence(timeout: 5))
        snapshot(app,"01-今日-浅色")
        app.tabBars.buttons["课表"].tap()
        XCTAssertTrue(app.staticTexts["演示课表"].waitForExistence(timeout: 5))
        app.segmentedControls.buttons["周历"].tap()
        snapshot(app,"02-周课表")
        app.tabBars.buttons["服务"].tap()
        XCTAssertTrue(app.navigationBars["校园服务"].waitForExistence(timeout: 5))
        snapshot(app,"03-校园服务")
        app.tabBars.buttons["今日"].tap()
        app.buttons["添加课程"].tap()
        let title = app.textFields["课程名称"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        title.tap(); title.typeText("Native UI Test")
        app.navigationBars.buttons["保存"].tap()
        XCTAssertTrue(app.navigationBars["今日"].waitForExistence(timeout: 5))
        let saved = app.staticTexts["Native UI Test"].firstMatch
        for _ in 0..<4 { if saved.exists { break }; app.swipeUp() }
        XCTAssertTrue(saved.exists)
    }
    @MainActor func testDarkAppearanceAndPrivacy() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-privacyAccepted","YES","-appearance","dark"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["今日"].waitForExistence(timeout: 12))
        snapshot(app,"04-今日-深色")
        app.tabBars.buttons["我的"].tap()
        let privacy = app.buttons["隐私说明"].firstMatch
        for _ in 0..<9 { if privacy.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(privacy.isHittable)
        privacy.tap()
        XCTAssertTrue(app.navigationBars["隐私说明"].waitForExistence(timeout: 5))
    }
    @MainActor func testCampusPlaceSearch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-privacyAccepted","YES","-appearance","light"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["校园"].waitForExistence(timeout: 12))
        app.tabBars.buttons["校园"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        search.tap(); search.typeText("WH1101")
        let result = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "place-result-")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 8))
        result.tap()
        XCTAssertTrue(app.buttons["使用 Apple 地图导航"].waitForExistence(timeout: 5))
        snapshot(app,"05-校园地图-教室搜索")
    }
    @MainActor func testAcademicServicesUseNativeScreens() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-privacyAccepted","YES","-appearance","light"]
        app.launch()
        enableDemo(app)
        app.tabBars.buttons["服务"].tap()
        app.buttons["我的成绩"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["我的成绩"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.webViews.count,0)
        XCTAssertTrue(app.buttons["sync-grades"].exists)
        snapshot(app,"06-原生成绩")
    }
    @MainActor func testAcademicWebsiteFallbackAndReturn() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-privacyAccepted", "YES", "-appearance", "light"]
        app.launch()
        enableDemo(app)
        app.tabBars.buttons["服务"].tap()
        app.buttons["我的成绩"].firstMatch.tap()
        XCTAssertTrue(app.buttons["website-grades"].waitForExistence(timeout: 5))
        app.buttons["website-grades"].tap()
        XCTAssertTrue(app.navigationBars["成绩查询"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["网页操作"].exists)
        app.navigationBars["成绩查询"].buttons["完成"].tap()
        XCTAssertTrue(app.buttons["sync-grades"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.webViews.count, 0)
        snapshot(app, "07-教务网页返回原生页面")
    }
    @MainActor func testServiceSearchAndWebsiteEntry() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-privacyAccepted", "YES", "-appearance", "light"]
        app.launch()
        app.tabBars.buttons["服务"].tap()
        let search = app.searchFields.firstMatch
        search.tap(); search.typeText("zzzz-no-service")
        XCTAssertTrue(app.staticTexts["service-search-empty"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["我的成绩"].exists)
        snapshot(app, "08-服务搜索空状态")
        search.buttons.firstMatch.tap()
        search.typeText("图书馆")
        let library = app.buttons["service-library"]
        XCTAssertTrue(library.waitForExistence(timeout: 5))
        library.tap()
        XCTAssertTrue(app.navigationBars["图书馆"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["网页操作"].exists)
        snapshot(app, "09-保留图书馆网页入口")
        app.navigationBars["图书馆"].buttons["完成"].tap()
    }
    @MainActor func testAccessibilityTextSizeInNativeAcademicScreens() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-privacyAccepted", "YES", "-appearance", "dark",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        enableDemo(app)
        app.tabBars.buttons["服务"].tap()
        app.buttons["我的成绩"].firstMatch.tap()
        XCTAssertTrue(app.buttons["sync-grades"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["sync-grades"].isHittable)
        snapshot(app, "10-原生成绩-辅助功能大字体")
        app.tabBars.buttons["课表"].tap()
        XCTAssertTrue(app.buttons["下一周"].waitForExistence(timeout: 5))
        app.buttons["下一周"].tap()
        XCTAssertTrue(app.staticTexts["第 2 周"].exists)
        snapshot(app, "11-课表-辅助功能大字体")
    }
    @MainActor func testAutomaticSyncStartsAndCanBeCancelled() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-privacyAccepted", "YES", "-appearance", "light"]
        app.launch()
        app.tabBars.buttons["服务"].tap()
        app.buttons["我的成绩"].firstMatch.tap()
        let login = app.navigationBars["学校身份认证"]
        let cancel = app.buttons["cancel-sync-grades"]
        let error = app.descendants(matching: .any)["sync-error-grades"].firstMatch
        let started = NSPredicate { _, _ in login.exists || cancel.exists || error.exists }
        let expectation = XCTNSPredicateExpectation(predicate: started, object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 12), .completed)
        if login.exists { login.buttons["取消"].tap() }
        else if cancel.exists { cancel.tap() }
        XCTAssertTrue(app.buttons["website-grades"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["sync-grades"].isEnabled)
        snapshot(app, "12-自动同步启动与取消")
    }
    @MainActor func testChargingPileNativeScreen() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-privacyAccepted", "YES", "-appearance", "light"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["服务"].waitForExistence(timeout: 12))
        app.tabBars.buttons["服务"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        search.tap(); search.typeText("充电桩")
        let entry = app.buttons["service-charging"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.tap()
        XCTAssertTrue(app.navigationBars["空闲充电桩"].waitForExistence(timeout: 8))
        // 内置目录保证即使断网也能渲染设备行。
        let pile = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "pile-")).firstMatch
        XCTAssertTrue(pile.waitForExistence(timeout: 15))
        snapshot(app, "13-空闲充电桩原生")
        app.navigationBars["空闲充电桩"].buttons["完成"].tap()
    }
    @MainActor private func enableDemo(_ app: XCUIApplication) {
        XCTAssertTrue(app.tabBars.buttons["我的"].waitForExistence(timeout: 12))
        app.tabBars.buttons["我的"].tap()
        let demo = app.switches["demoMode"].firstMatch
        for _ in 0..<8 { if demo.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(demo.isHittable)
        let toggle = demo.switches.firstMatch.exists ? demo.switches.firstMatch : demo
        if toggle.value as? String != "1" { toggle.tap() }
        XCTAssertTrue(app.staticTexts["演示模式已开启"].waitForExistence(timeout: 5))
    }
    @MainActor func snapshot(_ app: XCUIApplication,_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways
        add(attachment)
    }
}
