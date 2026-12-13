import XCTest

final class OpenOSINTUITests: XCTestCase {
    func testPassiefDomeinEnBronnen() throws {
        let app = XCUIApplication()
        app.launch()

        // Weigert persoonsgegevens als invoer.
        let veld = app.textFields["domein"]
        XCTAssertTrue(veld.waitForExistence(timeout: 20))
        veld.click(); veld.typeKey("a", modifierFlags: .command); veld.typeText("iemand@example.com")
        app.buttons["zoekDomein"].click()
        XCTAssertTrue(app.staticTexts["fout"].waitForExistence(timeout: 5))

        // Passieve test op example.com via bestaande lokale server.
        veld.click(); veld.typeKey("a", modifierFlags: .command); veld.typeText("example.com")
        app.buttons["zoekDomein"].click()
        let dns = app.staticTexts["resultaat-search_dns"], rdap = app.staticTexts["resultaat-search_rdap"]
        XCTAssertTrue(dns.waitForExistence(timeout: 90))
        XCTAssertTrue(rdap.waitForExistence(timeout: 90))
        XCTAssertTrue(dns.value.map { "\($0)" }?.contains("NS:") ?? dns.label.contains("NS:"))
        XCTAssertTrue((rdap.value.map { "\($0)" } ?? rdap.label).contains("Internet Assigned Numbers Authority"))
        foto(app, "1-domein")

        app.buttons["owen"].click()
        let s = app.staticTexts["samenvatting"]
        XCTAssertTrue(s.waitForExistence(timeout: 150))
        print("OWEN:", s.value ?? s.label)
        foto(app, "2-owen")

        // Source Finder: openbare bronnen met licentie en onderhoud.
        app.outlines.staticTexts["Bronnen zoeken"].click()
        app.buttons["zoekBronnen"].click()
        let teller = app.staticTexts["bronTeller"]
        XCTAssertTrue(teller.waitForExistence(timeout: 120))
        print("BRONNEN:", teller.value ?? teller.label)
        foto(app, "3-bronnen")
    }

    private func foto(_ app: XCUIApplication, _ naam: String) {
        let a = XCTAttachment(screenshot: app.windows.firstMatch.screenshot()); a.name = naam; a.lifetime = .keepAlways; add(a)
    }
}
