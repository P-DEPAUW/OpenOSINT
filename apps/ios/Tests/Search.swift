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
  let domainTab=app.tabBars.buttons["Domein"]
  domainTab.tap()
  let d=app.textFields["domain"]
  if !d.waitForExistence(timeout:3) { domainTab.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5)).tap() }
  XCTAssertTrue(d.waitForExistence(timeout:8))
  d.tap();d.typeText("example.com")
  app.buttons["Opzoeken"].tap()
  let found=NSPredicate(format:"label BEGINSWITH 'example.com'")
  expectation(for:found,evaluatedWith:app.staticTexts["register"])
  waitForExpectations(timeout:25)
  capture("OpenOSINT-domain-result")
 }
 func testSourcesSettings(){
  let app=XCUIApplication();app.launch()
  app.tabBars.buttons["Instellingen"].tap()
  let github=app.switches["githubEnabled"], apis=app.switches["apisEnabled"]
  XCTAssertTrue(github.waitForExistence(timeout:10));XCTAssertTrue(apis.exists)
  if github.value as? String == "1" {github.coordinate(withNormalizedOffset:CGVector(dx:0.93,dy:0.5)).tap()}
  if apis.value as? String == "1" {apis.coordinate(withNormalizedOffset:CGVector(dx:0.93,dy:0.5)).tap()}
  XCTAssertEqual(github.value as? String,"0");XCTAssertEqual(apis.value as? String,"0")
  app.tabBars.buttons["Bronnen"].tap()
  XCTAssertTrue(app.buttons["zoekBronnen"].waitForExistence(timeout:10))
  XCTAssertFalse(app.buttons["zoekBronnen"].isEnabled)
  app.tabBars.buttons["Instellingen"].tap()
  if github.value as? String == "0" {github.coordinate(withNormalizedOffset:CGVector(dx:0.93,dy:0.5)).tap()}
  if apis.value as? String == "0" {apis.coordinate(withNormalizedOffset:CGVector(dx:0.93,dy:0.5)).tap()}
  capture("OpenOSINT-sources")
  app.tabBars.buttons["Bronnen"].tap()
  XCTAssertTrue(app.buttons["zoekBronnen"].waitForExistence(timeout:10))
  XCTAssertTrue(app.buttons["zoekBronnen"].isEnabled)
 }
 private func capture(_ name:String) {
  let attachment=XCTAttachment(screenshot:XCUIScreen.main.screenshot())
  attachment.name=name;attachment.lifetime = .keepAlways;add(attachment)
 }
}
