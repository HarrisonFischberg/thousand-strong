import XCTest
@testable import ThousandStrong

@MainActor
final class ProgressTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "thousandstrong.tests"

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    private func makeStore() -> ProgressStore { ProgressStore(defaults: defaults, key: "save") }

    func testUpgradeCostsEscalateAndCap() {
        for kind in UpgradeKind.allCases {
            var last = 0
            for level in 0..<UpgradeKind.maxLevel {
                let cost = try! XCTUnwrap(kind.cost(atLevel: level))
                XCTAssertGreaterThan(cost, last, "\(kind) cost does not grow at \(level)")
                last = cost
            }
            XCTAssertNil(kind.cost(atLevel: UpgradeKind.maxLevel))
        }
    }

    func testWeaponUnlockCostsEscalate() {
        XCTAssertEqual(Weapon.allCases.map(\.unlockCost), Weapon.allCases.map(\.unlockCost).sorted())
        XCTAssertEqual(Weapon.blaster.unlockCost, 0)
    }

    func testBuyingRequiresCoinsAndPersists() {
        let store = makeStore()
        XCTAssertFalse(store.buy(.damage), "cannot buy with zero coins")
        store.recordRun(level: 1, won: true, stars: 3, coins: 500)
        let price = store.cost(of: .damage)!
        XCTAssertTrue(store.buy(.damage))
        XCTAssertEqual(store.level(of: .damage), 1)
        XCTAssertEqual(store.data.coins, 500 - price)

        let reloaded = makeStore()
        XCTAssertEqual(reloaded.level(of: .damage), 1)
        XCTAssertEqual(reloaded.data.coins, 500 - price)
        XCTAssertEqual(reloaded.stars(for: 1), 3)
        XCTAssertEqual(reloaded.data.highestUnlocked, 2)
        XCTAssertEqual(reloaded.data.currentLevel, 2)
    }

    func testStarsKeepBestAndLossDoesNotUnlock() {
        let store = makeStore()
        store.recordRun(level: 1, won: true, stars: 3, coins: 10)
        store.recordRun(level: 1, won: true, stars: 1, coins: 10)
        XCTAssertEqual(store.stars(for: 1), 3)
        store.recordRun(level: 2, won: false, stars: 0, coins: 5)
        XCTAssertEqual(store.data.highestUnlocked, 2)
        XCTAssertEqual(store.data.currentLevel, 2)
        XCTAssertEqual(store.data.coins, 25)
    }

    func testWeaponUnlockAndEquipPersist() {
        let store = makeStore()
        XCTAssertFalse(store.unlock(.pulse))
        store.recordRun(level: 1, won: true, stars: 1, coins: 200)
        XCTAssertTrue(store.unlock(.pulse))
        XCTAssertEqual(store.data.equippedWeapon, .pulse)
        store.equip(.rocket) // locked, ignored
        XCTAssertEqual(store.data.equippedWeapon, .pulse)
        XCTAssertEqual(makeStore().data.equippedWeapon, .pulse)
        XCTAssertTrue(makeStore().isUnlocked(weapon: .pulse))
    }

    func testSettingsPersistAndResetKeepsThemWithUndo() {
        let store = makeStore()
        store.updateSettings { $0.music = false }
        store.recordRun(level: 1, won: true, stars: 2, coins: 300)
        let backup = store.resetProgress()
        XCTAssertEqual(store.data.coins, 0)
        XCTAssertEqual(store.data.highestUnlocked, 1)
        XCTAssertFalse(store.data.settings.music, "reset keeps settings")
        XCTAssertFalse(makeStore().data.settings.music)
        store.restore(backup)
        XCTAssertEqual(makeStore().data.coins, 300)
    }

    func testUnlockAll() {
        let store = makeStore()
        store.unlockAll()
        XCTAssertTrue(store.isUnlocked(level: 20))
        XCTAssertTrue(store.isUnlocked(level: 100))
    }

    /// A save from the 20-level build (20 stars, mid-campaign) loads into the 100-level campaign
    /// with every star, coin, upgrade and unlock intact and room for the new levels.
    func testTwentyLevelSaveLoadsIntoHundredLevels() throws {
        var old = SaveData()
        old.coins = 1234
        old.highestUnlocked = 13
        old.currentLevel = 13
        old.stars = [3, 3, 2, 3, 1, 3, 3, 3, 2, 3, 3, 1, 0, 0, 0, 0, 0, 0, 0, 0]
        old.upgrades = ["damage": 6, "fireRate": 5]
        old.unlockedWeapons = [.blaster, .pulse, .rocket]
        old.equippedWeapon = .rocket
        defaults.set(try JSONEncoder().encode(old), forKey: "save")

        let store = makeStore()
        XCTAssertEqual(store.data.stars.count, 100)
        XCTAssertEqual(Array(store.data.stars.prefix(20)), old.stars, "no star lost")
        XCTAssertEqual(Array(store.data.stars.dropFirst(20)), Array(repeating: 0, count: 80))
        XCTAssertEqual(store.data.coins, 1234)
        XCTAssertEqual(store.data.highestUnlocked, 13)
        XCTAssertEqual(store.data.currentLevel, 13)
        XCTAssertEqual(store.level(of: .damage), 6)
        XCTAssertEqual(store.data.unlockedWeapons, [.blaster, .pulse, .rocket])
        XCTAssertEqual(store.data.equippedWeapon, .rocket)
        XCTAssertTrue(store.isUnlocked(level: 13))
        XCTAssertFalse(store.isUnlocked(level: 14))

        // A finished 20-level campaign carries on into level 21.
        var done = old
        done.stars = Array(repeating: 3, count: 20)
        done.highestUnlocked = 20
        done.currentLevel = 20
        defaults.set(try JSONEncoder().encode(done), forKey: "save")
        let finished = makeStore()
        XCTAssertEqual(finished.stars(for: 20), 3)
        XCTAssertTrue(finished.isUnlocked(level: 21))
        XCTAssertEqual(finished.data.currentLevel, 21)
        finished.recordRun(level: 20, won: true, stars: 3, coins: 0)
        XCTAssertTrue(finished.isUnlocked(level: 21))
        XCTAssertEqual(finished.data.currentLevel, 21)
        XCTAssertEqual(finished.stars(for: 21), 0)
    }
}
