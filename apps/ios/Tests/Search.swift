import XCTest
final class Search:XCTestCase {
 func testSearch(){
  let app=XCUIApplication();app.launchEnvironment["OPENOSINT_UI_TEST_CAPTURE"]="1";app.launch()
  XCTAssertTrue(app.staticTexts["scanIdle"].waitForExistence(timeout:10))
  capture("OpenOSINT-idle")
  app.buttons["zoekBronnen"].tap()
  XCTAssertTrue(app.staticTexts["scanActive"].waitForExistence(timeout:4))
  capture("OpenOSINT-scan")
  XCTAssertTrue(app.staticTexts["bronTeller"].waitForExistence(timeout:50))
  XCTAssertTrue(app.staticTexts["scanIdle"].exists)
  app.tabBars.buttons["Domein"].tap()
  let d=app.textFields["domain"];d.tap();d.typeText("example.com")
  app.buttons["Opzoeken"].tap()
  let found=NSPredicate(format:"label BEGINSWITH 'example.com'")
  expectation(for:found,evaluatedWith:app.staticTexts["register"])
  waitForExpectations(timeout:25)
  capture("OpenOSINT-domain-result")
 }
 private func capture(_ name:String) {
  let attachment=XCTAttachment(screenshot:XCUIScreen.main.screenshot())
  attachment.name=name;attachment.lifetime = .keepAlways;add(attachment)
 }
}
