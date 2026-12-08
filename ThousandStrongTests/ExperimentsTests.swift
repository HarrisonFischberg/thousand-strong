import XCTest
@testable import ThousandStrong

final class ExperimentsTests: XCTestCase {
    override func tearDown() { Experiments.setAll(false) }

    func testFlagsDefaultOffAndToggle() throws {
        try XCTSkipIf(ProcessInfo.processInfo.arguments.contains("-evolve_all"))
        Experiments.setAll(false)
        for e in Experiment.allCases { XCTAssertFalse(Experiments.isOn(e), e.rawValue) }
        let e = try XCTUnwrap(Experiment.allCases.first)
        Experiments.set(e, true)
        XCTAssertTrue(Experiments.isOn(e))
    }

    func testOverridesLiveOutsideTheSave() {
        Experiments.setAll(true)
        for e in Experiment.allCases { XCTAssertNil(UserDefaults.standard.object(forKey: e.rawValue)) }
    }
}
