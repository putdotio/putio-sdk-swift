import Foundation

/// A file's played state, derived from its `start_from` and the account's
/// `played_threshold_percent`.
public enum PutioPlaybackState: Equatable, Sendable {
  case unplayed
  case started(position: Int)
  case played

  static let defaultPlayedThresholdPercent = 90

  /// Derives the played state without an API client or I/O.
  /// A missing threshold, or one outside 0...100, counts as 90.
  public static func from(startFrom: Int?, playedThresholdPercent: Int?) -> PutioPlaybackState {
    guard let startFrom, startFrom > 0 else { return .unplayed }
    if startFrom == 1 { return .played }

    let threshold =
      playedThresholdPercent.flatMap { (0...100).contains($0) ? $0 : nil }
      ?? defaultPlayedThresholdPercent
    return threshold == 0 ? .played : .started(position: startFrom)
  }
}
