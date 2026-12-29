import TextInsertion

/// What happened to one utterance, without its text: timings, sizes, and the
/// outcome, so settings can be tuned from the activity log afterwards.
struct UtteranceReport: Encodable, Sendable {
  enum Outcome: String, Encodable, Sendable {
    case inserted = "inserted"
    case noTextField = "noTextField"
    case inputMethodUnavailable = "inputMethodUnavailable"
    case blockedBySecureInput = "blockedBySecureInput"
    case discarded = "discarded"
    case empty = "empty"
    case noAudio = "noAudio"
    case failed = "failed"
  }

  var outcome: Outcome
  var handsFree: Bool
  /// From the start of recording to release, the second tap, or Escape.
  var recordedMs: Int
  /// From release to the final transcript.
  var finalMs: Int?
  /// From release to the input method's answer.
  var insertMs: Int?
  var rawCharacters: Int?
  /// After filler removal, self-correction, and the dictionary.
  var characters: Int?
  var peakLevel: Float
  var error: String?
}

extension UtteranceReport.Outcome {
  init(_ insertion: InsertionOutcome) {
    switch insertion {
    case .inserted: self = .inserted
    case .noTextField: self = .noTextField
    case .inputMethodUnavailable: self = .inputMethodUnavailable
    case .blockedBySecureInput: self = .blockedBySecureInput
    }
  }
}
