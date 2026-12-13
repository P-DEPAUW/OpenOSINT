import XCTest
final class Search:XCTestCase {
 func testSearch(){
  let app=XCUIApplication();app.launch()
  app.buttons["zoekBronnen"].tap()
  XCTAssertTrue(app.staticTexts["bronTeller"].waitForExistence(timeout:50))
  app.tabBars.buttons["Domein"].tap()
  let d=app.textFields["domain"];d.tap();d.typeText("example.com")
  app.buttons["Opzoeken"].tap()
  let found=NSPredicate(format:"label BEGINSWITH 'example.com'")
  expectation(for:found,evaluatedWith:app.staticTexts["register"])
  waitForExpectations(timeout:25)
 }
}
