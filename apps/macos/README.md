# OpenOSINT voor Mac (native)

SwiftUI-schil, donker, rond de bestaande lokale OpenOSINT-server (`http://127.0.0.1:8096`, LaunchAgent `be.h0m3.openosint-web`) en Source Finder (`openosint/source_finder.py`).

- **Domein (passief):** DNS en RDAP via `/api/run/search_dns|search_rdap`. Enkel domeinnamen; e-mail, personen en telefoon worden geweigerd.
- **Bronnen zoeken:** Source Finder (GitHub + APIs.guru) met licentie, onderhoud, sterren en specificatiecontrole. Prijs blijft "onbekend" tot bewezen.
- **Owen:** lokale Qwen (LM Studio 127.0.0.1:1235). Antwoord met namen/getallen die niet letterlijk in de resultaten staan wordt geweigerd; dan vaste samenvatting.
- Icoon: bestaand `OSINT.app`-icoon (T9 `Applications/H0M3 Tools`).

Bouwen: `xcodegen generate && xcodebuild -scheme OpenOSINT build`.
Testen: `UITests/` (XCUITest, vereist Automation Mode = beheerderswachtwoord) of `AXTest/` (toegankelijkheid, scherm ontgrendeld).
