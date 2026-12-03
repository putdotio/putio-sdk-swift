import PutioSDK
import XCTest

final class PutioSDKPlaybackStateTests: XCTestCase {
  func testDerivationTable() {
    let cases: [(startFrom: Int?, threshold: Int?, expected: PutioPlaybackState)] = [
      (nil, 90, .unplayed),
      (0, 90, .unplayed),
      (-5, 90, .unplayed),
      (-5, 0, .unplayed),
      (1, 90, .played),
      (1, 0, .played),
      (1, nil, .played),
      (2, 90, .started(position: 2)),
      (754, 90, .started(position: 754)),
      (754, 100, .started(position: 754)),
      (754, 1, .started(position: 754)),
      (754, 0, .played),
    ]

    for row in cases {
      XCTAssertEqual(
        PutioPlaybackState.from(startFrom: row.startFrom, playedThresholdPercent: row.threshold),
        row.expected,
        "startFrom: \(String(describing: row.startFrom)), threshold: \(String(describing: row.threshold))"
      )
    }
  }

  func testInvalidThresholdCountsAsAccountDefault() {
    for threshold in [nil, -1, 101, Int.min, Int.max] {
      XCTAssertEqual(
        PutioPlaybackState.from(startFrom: 754, playedThresholdPercent: threshold),
        .started(position: 754),
        "threshold: \(String(describing: threshold))"
      )
    }
  }
}
