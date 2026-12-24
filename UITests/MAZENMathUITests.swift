import XCTest

final class MAZENMathUITests:XCTestCase{
    private var app:XCUIApplication!
    override func setUpWithError() throws {
        continueAfterFailure=false
        app=XCUIApplication()
        app.launchArguments += ["-tutorEnabled","NO","-animations","NO","-appearance","light"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
    }
    override func tearDownWithError() throws {XCUIDevice.shared.orientation = .portrait}
    private func openNotebook(full:Bool=true){
        let open=app.buttons["home.notebook"]
        XCTAssertTrue(open.waitForExistence(timeout:12))
        open.tap()
        let example=app.buttons["notebook.example"]
        XCTAssertTrue(example.waitForExistence(timeout:5));example.tap()
        app.buttons[full ? "ملء الشاشة":"نصف الشاشة"].tap()
        XCTAssertTrue(app.buttons["notebook.close"].waitForExistence(timeout:8))
    }
    func testHomeAndNotebookCenterPortraitLandscape(){
        openNotebook()
        let paper=app.descendants(matching:.any).matching(identifier:"notebook.paper").firstMatch
        XCTAssertTrue(paper.waitForExistence(timeout:8))
        let initial=paper.frame
        XCTAssertGreaterThan(initial.width,0)
        XCTAssertLessThan(abs(initial.midX-app.frame.midX),24)
        // Horizontal drag must not displace the document.
        let from=paper.coordinate(withNormalizedOffset:CGVector(dx:0.3,dy:0.4))
        let to=paper.coordinate(withNormalizedOffset:CGVector(dx:0.7,dy:0.4))
        from.press(forDuration:0.1,thenDragTo:to)
        XCTAssertLessThan(abs(paper.frame.midX-initial.midX),12)
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(paper.waitForExistence(timeout:8))
        XCTAssertLessThan(abs(paper.frame.midX-app.frame.midX),30)
        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.buttons["notebook.close"].waitForExistence(timeout:6))
        app.buttons["notebook.close"].tap()
    }
    func testStepVerificationDoesNotRevealBeforeAnswer(){
        openNotebook()
        let next=app.buttons["notebook.next"]
        XCTAssertTrue(next.waitForExistence(timeout:5))
        if next.isEnabled{next.tap()}
        let input=app.textFields["notebook.stepAnswer"]
        XCTAssertTrue(input.waitForExistence(timeout:10))
        XCTAssertFalse(next.isEnabled)
        if !input.isHittable{app.swipeUp()}
        input.tap();input.typeText("5")
        let verify=app.buttons["notebook.check"]
        if !verify.isHittable{app.swipeUp()}
        verify.tap()
        XCTAssertTrue(app.staticTexts["notebook.feedback"].waitForExistence(timeout:5))
        XCTAssertFalse(next.isEnabled)
    }
    func testHalfNotebookAndDrawing(){
        openNotebook(full:false)
        XCTAssertTrue(app.buttons["notebook.close"].exists)
        app.buttons["notebook.close"].tap()
        let drawing=app.buttons["root.drawing"]
        XCTAssertTrue(drawing.waitForExistence(timeout:5));drawing.tap()
        app.buttons["نصف الشاشة"].tap()
        let close=app.buttons["إغلاق الرسام"]
        XCTAssertTrue(close.waitForExistence(timeout:6));close.tap()
    }
    func testCalculator(){
        let calculator=app.buttons["root.calculator"]
        XCTAssertTrue(calculator.waitForExistence(timeout:10));calculator.tap()
        for key in ["7","×","8","="]{
            let button=app.buttons[key]
            if !button.isHittable {app.scrollViews.firstMatch.swipeUp()}
            XCTAssertTrue(button.exists);button.tap()
        }
        XCTAssertEqual(app.staticTexts["calculator.result"].label,"56")
    }
    func testSettingsAndStats(){
        let settings=app.tabBars.buttons["الإعدادات"]
        XCTAssertTrue(settings.waitForExistence(timeout:8));settings.tap()
        if !app.staticTexts["صوت المعلم"].exists{app.swipeUp()}
        XCTAssertTrue(app.staticTexts["صوت المعلم"].waitForExistence(timeout:5))
        app.tabBars.buttons["إنجازاتي"].tap()
        if !app.staticTexts["تقويم التدريب"].exists{app.swipeUp()}
        XCTAssertTrue(app.staticTexts["تقويم التدريب"].waitForExistence(timeout:8))
    }
}
