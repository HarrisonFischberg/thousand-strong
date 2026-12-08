import XCTest
@testable import ThousandStrong

final class UpgradePreviewTests: XCTestCase {
    func testEveryNextLevelShowsADifferentValue() {
        for kind in UpgradeKind.allCases {
            for level in 0..<UpgradeKind.maxLevel {
                XCTAssertNotEqual(kind.previewValue(level: level), kind.previewValue(level: level + 1),
                                  "\(kind) level \(level) would show no gain")
            }
        }
    }

    func testPreviewShowsTheRealNumbers() {
        XCTAssertEqual(UpgradeKind.damage.previewValue(level: 1), "+20%")      // 1.2 - 1 is 0.19999 in floating point
        XCTAssertEqual(UpgradeKind.fireRate.previewValue(level: 3), "+36%")
        XCTAssertEqual(UpgradeKind.coinBonus.previewValue(level: 3), "+30%")
        XCTAssertEqual(UpgradeKind.startSquad.previewValue(level: 2), "9")
        XCTAssertEqual(UpgradeKind.unitHP.previewValue(level: 1), "1.25")
        XCTAssertEqual(UpgradeKind.powerDuration.previewValue(level: 1), "9.5s")
        XCTAssertEqual(UpgradeKind.powerDuration.previewValue(level: 4), "14s")
    }

    func testFlagOffKeepsTheOriginalDescriptionsUnchanged() {
        XCTAssertEqual(UpgradeKind.damage.effectDescription(level: 0), "+0% damage")
        XCTAssertEqual(UpgradeKind.coinBonus.effectDescription(level: 5), "+50% coins")
        XCTAssertEqual(UpgradeKind.unitHP.effectDescription(level: 2), "1.5 hits per unit")
    }
}
