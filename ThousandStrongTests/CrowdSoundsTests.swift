import XCTest
import AVFoundation
@testable import ThousandStrong

final class CrowdSoundsTests: XCTestCase {
    func testBiggerGainsPlayHigherTiers() {
        XCTAssertEqual(SFX.squadGain(1), .gainSmall)
        XCTAssertEqual(SFX.squadGain(4), .gainSmall)
        XCTAssertEqual(SFX.squadGain(5), .gainMid)
        XCTAssertEqual(SFX.squadGain(19), .gainMid)
        XCTAssertEqual(SFX.squadGain(20), .gainBig)
        XCTAssertEqual(SFX.squadGain(500), .gainBig)
        let order: [SFX] = [.gainSmall, .gainMid, .gainBig]
        var last = 0
        for g in 0...300 {
            let tier = order.firstIndex(of: SFX.squadGain(g))!
            XCTAssertGreaterThanOrEqual(tier, last, "tier must never drop as the gain grows (gain \(g))")
            last = tier
        }
    }

    func testNewSoundsAreAudibleAndNotClipped() throws {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        for sfx in [SFX.gainSmall, .gainMid, .gainBig, .squadLoss] {
            let buf = try XCTUnwrap(Synth.buffer(for: sfx, format: format), "\(sfx)")
            let data = try XCTUnwrap(buf.floatChannelData?[0])
            var peak: Float = 0
            for i in 0..<Int(buf.frameLength) { peak = max(peak, abs(data[i])) }
            XCTAssertGreaterThan(peak, 0.1, "\(sfx) is nearly silent")
            XCTAssertLessThan(peak, 0.99, "\(sfx) clips")
            XCTAssertGreaterThan(buf.frameLength, 2_000, "\(sfx) is shorter than 45 ms")
            XCTAssertLessThan(Double(buf.frameLength) / 44_100, 0.5, "\(sfx) is too long for a pickup")
        }
    }

    func testGainBigIsLongerThanGainSmall() throws {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        let small = try XCTUnwrap(Synth.buffer(for: .gainSmall, format: format)).frameLength
        let big = try XCTUnwrap(Synth.buffer(for: .gainBig, format: format)).frameLength
        XCTAssertGreaterThan(big, small)
    }

    func testEverySoundStillHasABufferAfterTheAdditions() throws {
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        for sfx in SFX.allCases { XCTAssertNotNil(Synth.buffer(for: sfx, format: format), "\(sfx)") }
    }

    /// Opt-in: SOUND_DUMP_DIR=/some/dir writes each synthesized sound as a .wav so it can be listened to or plotted.
    func testDumpSoundsWhenAsked() throws {
        let env = ProcessInfo.processInfo.environment["SOUND_DUMP_DIR"]
        try XCTSkipUnless(env != nil, "set SOUND_DUMP_DIR to run")
        let dir = try XCTUnwrap(env)
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        for sfx in SFX.allCases {
            let buf = try XCTUnwrap(Synth.buffer(for: sfx, format: format))
            let url = URL(fileURLWithPath: dir).appendingPathComponent("\(sfx.rawValue).wav")
            let file = try AVAudioFile(forWriting: url, settings: [AVFormatIDKey: kAudioFormatLinearPCM,
                                                                    AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
                                                                    AVLinearPCMBitDepthKey: 16])
            try file.write(from: buf)
        }
    }
}
