import Foundation
import XCTest
@testable import MinuitCore

final class PresentationTests: XCTestCase {
    func testGreeting() {
        XCTAssertEqual(Greeting.text(for: utc("2026-11-02 08:00"), timeZone: paris), "Bonjour")        // 09:00
        XCTAssertEqual(Greeting.text(for: utc("2026-11-02 13:00"), timeZone: paris), "Bon après-midi") // 14:00
        XCTAssertEqual(Greeting.text(for: utc("2026-11-02 19:30"), timeZone: paris), "Bonsoir")        // 20:30
        XCTAssertEqual(Greeting.text(for: utc("2026-11-02 23:30"), timeZone: paris), "Bonne nuit")     // 00:30
    }

    func testQualityBadge() {
        XCTAssertEqual(QualityBadge.parse("FR: TF1 FHD"), .fhd)
        XCTAssertEqual(QualityBadge.parse("Canal+ 4K"), .uhd)
        XCTAssertEqual(QualityBadge.parse("beIN SPORTS 1 ᴴᴰ"), .hd)
        XCTAssertEqual(QualityBadge.parse("Arte UHD HDR"), .uhd)
        XCTAssertEqual(QualityBadge.parse("France 2 (1080p)"), .fhd)
        XCTAssertEqual(QualityBadge.parse("M6 SD"), .sd)
        XCTAssertNil(QualityBadge.parse("HDTV Chill"), "« HDTV » n'est pas un marqueur isolé")
        XCTAssertNil(QualityBadge.parse("Shadow"))
        XCTAssertNil(QualityBadge.parse("France 5"))
    }

    func testRemainingTimeLabel() {
        let now = utc("2026-11-02 20:00")
        XCTAssertEqual(RemainingTime.label(until: utc("2026-11-02 20:41"), from: now), "Encore 41 min")
        XCTAssertEqual(RemainingTime.label(until: utc("2026-11-02 21:26"), from: now), "Encore 1 h 26")
        XCTAssertEqual(RemainingTime.label(until: utc("2026-11-02 22:00"), from: now), "Encore 2 h")
        XCTAssertEqual(RemainingTime.label(until: utc("2026-11-02 22:05"), from: now), "Encore 2 h 05")
        // Moins d'une minute : jamais « Encore 0 min » ; programme fini : rien.
        XCTAssertEqual(RemainingTime.label(until: now.addingTimeInterval(20), from: now), "Se termine")
        XCTAssertNil(RemainingTime.label(until: now, from: now))
    }

    func testLogoTileStyle() {
        let red = LogoTile.RGB(r: 0.8, g: 0.1, b: 0.1)
        XCTAssertEqual(LogoTile.style(for: .init(edgeOpacity: 1, edgeColor: red, edgeVariance: 0.02, contentLuminance: 0.4)), .solid(red))
        // Bords opaques mais hétérogènes (photo) : on ne prolonge pas.
        XCTAssertEqual(LogoTile.style(for: .init(edgeOpacity: 1, edgeColor: red, edgeVariance: 0.3, contentLuminance: 0.3)), .light)
        // Logo détouré blanc : tuile sombre ; logo détouré sombre : tuile claire.
        XCTAssertEqual(LogoTile.style(for: .init(edgeOpacity: 0.1, edgeColor: red, edgeVariance: 0, contentLuminance: 0.9)), .dark)
        XCTAssertEqual(LogoTile.style(for: .init(edgeOpacity: 0, edgeColor: red, edgeVariance: 0, contentLuminance: 0.2)), .light)
        XCTAssertEqual(LogoTile.RGB(r: 1, g: 1, b: 1).luminance, 1, accuracy: 0.0001)
    }

    func testOnlySingleColourDarkLogosAreTinted() {
        let c = LogoTile.RGB(r: 0, g: 0, b: 0)
        XCTAssertTrue(LogoTile.canBeTinted(.init(edgeOpacity: 0, edgeColor: c, edgeVariance: 0, contentLuminance: 0.1, contentSpread: 0.02)))
        XCTAssertFalse(LogoTile.canBeTinted(.init(edgeOpacity: 0, edgeColor: c, edgeVariance: 0, contentLuminance: 0.3, contentSpread: 0.3)),
                       "un logo à plusieurs couleurs garde les siennes")
        XCTAssertFalse(LogoTile.canBeTinted(.init(edgeOpacity: 0, edgeColor: c, edgeVariance: 0, contentLuminance: 0.9, contentSpread: 0)))
        XCTAssertFalse(LogoTile.canBeTinted(.init(edgeOpacity: 1, edgeColor: c, edgeVariance: 0, contentLuminance: 0.1, contentSpread: 0)))
    }

    func testChannelColourIsStableSharedByVariantsAndReadable() {
        XCTAssertEqual(ChannelColor.color(for: "FR: Horizon FHD"), ChannelColor.color(for: "FR: Horizon 4K"))
        XCTAssertEqual(ChannelColor.color(for: "Horizon"), ChannelColor.color(for: "Horizon"))
        XCTAssertGreaterThan(Set((1...40).map { ChannelColor.color(for: "Chaîne \($0)").r }).count, 5, "les chaînes se répartissent")
        for colour in ChannelColor.palette { XCTAssertLessThan(colour.luminance, 0.36, "assez sombre pour un logo ivoire") }
    }
}
