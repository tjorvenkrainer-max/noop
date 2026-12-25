import Foundation

/// #2869: a "write, wait for the ack, read back, judge, retry" exchange as a pure state machine.
///
/// The WHOOP 4.0 serves one command at a time. Hardware logs on #2869/#2976 show a GET_CLOCK sent straight
/// behind SET_CLOCK going unanswered, while a GET sent after the SET reply (or about a second) is answered.
/// The strap clock and the firmware alarm both need exactly this shape, so they share one machine:
/// BLEManager supplies the bytes, this type only decides WHEN to write and when to stop.
///
/// It always terminates: every waiting phase has a deadline, attempts are capped, and `isBusy` turns false
/// at `hardLimit` even if no tick is ever delivered, so nothing downstream can wait on it forever.
struct ReadbackSequencer: Equatable {
    enum Action: Equatable {
        case sendSet(attempt: Int)
        case sendGet(attempt: Int)
        case finished(Outcome)
    }

    enum Outcome: Equatable {
        /// The value read back matches what was written.
        case confirmed
        /// The strap answered, but every answer disagreed with what was written.
        case mismatch
        /// The strap never answered the read.
        case noReply
    }

    private enum Phase: Equatable {
        case idle
        case awaitingAck(until: TimeInterval, remaining: Int)
        case awaitingReply(until: TimeInterval)
    }

    static let ackWait: TimeInterval = 1
    static let replyWait: TimeInterval = 3
    static let maxAttempts = 3
    /// Longest an exchange can own the link: every attempt running into both timeouts, plus slack.
    static let hardLimit: TimeInterval = Double(maxAttempts) * (ackWait + replyWait) + 3

    private var phase: Phase = .idle
    private var startedAt: TimeInterval = 0
    private(set) var attempt = 0
    /// True once any read in this exchange was answered, matching or not.
    private(set) var sawReply = false

    /// When `tick` next has something to do; nil while idle.
    var nextDeadline: TimeInterval? {
        switch phase {
        case .idle: return nil
        case .awaitingAck(let until, _), .awaitingReply(let until): return until
        }
    }

    func isBusy(now: TimeInterval) -> Bool {
        guard phase != .idle else { return false }
        // `now < startedAt` is the phone clock jumping backwards mid-exchange: treat it as expired too.
        return now >= startedAt && now - startedAt < Self.hardLimit
    }

    mutating func start(now: TimeInterval) -> [Action] {
        startedAt = now
        attempt = 0
        sawReply = false
        return nextAttempt(now: now)
    }

    /// The caller wrote `count` frames that may each be acked. With two SET_CLOCK forms on the wire the read
    /// waits for both answers, or for the ack timeout when the firmware only answers one of them.
    mutating func expectAcks(_ count: Int) {
        if case .awaitingAck(let until, _) = phase { phase = .awaitingAck(until: until, remaining: max(1, count)) }
    }

    mutating func acked(now: TimeInterval) -> [Action] {
        guard case .awaitingAck(let until, let remaining) = phase else { return [] }
        if remaining > 1 {
            phase = .awaitingAck(until: until, remaining: remaining - 1)
            return []
        }
        return sendGet(now: now)
    }

    /// A read-back arrived. Ignored unless this exchange is waiting for one.
    mutating func replied(matches: Bool, now: TimeInterval) -> [Action] {
        guard case .awaitingReply = phase else { return [] }
        sawReply = true
        if matches { return finish(.confirmed) }
        return attempt < Self.maxAttempts ? nextAttempt(now: now) : finish(.mismatch)
    }

    mutating func tick(now: TimeInterval) -> [Action] {
        switch phase {
        case .idle:
            return []
        case .awaitingAck(let until, _):
            return now >= until ? sendGet(now: now) : []
        case .awaitingReply(let until):
            guard now >= until else { return [] }
            return attempt < Self.maxAttempts ? nextAttempt(now: now) : finish(sawReply ? .mismatch : .noReply)
        }
    }

    mutating func reset() { self = ReadbackSequencer() }

    private mutating func nextAttempt(now: TimeInterval) -> [Action] {
        attempt += 1
        phase = .awaitingAck(until: now + Self.ackWait, remaining: 1)
        return [.sendSet(attempt: attempt)]
    }

    private mutating func sendGet(now: TimeInterval) -> [Action] {
        phase = .awaitingReply(until: now + Self.replyWait)
        return [.sendGet(attempt: attempt)]
    }

    private mutating func finish(_ outcome: Outcome) -> [Action] {
        phase = .idle
        return [.finished(outcome)]
    }
}

/// What the app may claim about the strap's own clock.
struct StrapClockStatus: Equatable {
    enum State: Equatable { case correct, wrong, unknown }
    var state: State
    /// Strap clock minus phone clock, in seconds. Nil when the strap never answered.
    var deltaSeconds: Int?
    var checkedAt: Date

    /// Largest difference still called correct. SET_CLOCK carries whole seconds and the reply rides a radio
    /// link, so a second or two is noise rather than drift.
    static let toleranceSeconds = 5

    static func isCorrect(delta: Int) -> Bool { abs(delta) <= toleranceSeconds }

    static func make(outcome: ReadbackSequencer.Outcome, delta: Int?, at: Date) -> StrapClockStatus {
        switch outcome {
        case .confirmed: return .init(state: .correct, deltaSeconds: delta, checkedAt: at)
        case .mismatch:  return .init(state: .wrong, deltaSeconds: delta, checkedAt: at)
        case .noReply:   return .init(state: .unknown, deltaSeconds: nil, checkedAt: at)
        }
    }
}

/// What the app may claim about the alarm stored on the strap.
enum StrapAlarmStatus: Equatable {
    /// Waiting for a link, for the clock check, or for the read-back.
    case pending
    /// The strap read back exactly the time that was written.
    case confirmed(epoch: Int)
    /// The strap clock could not be confirmed, so the alarm was not written.
    case clockNotConfirmed
    /// The strap holds a different time, or none.
    case rejected
    /// The strap never answered the read-back.
    case noReply
}

/// #2869: per-strap memory that SET_CLOCK is only answered in the 9-byte form, keyed to the firmware it was
/// learned on. A firmware change invalidates it: newer firmware acks the 9-byte form WITHOUT latching it.
enum ClockFormMemory {
    static func legacyOnly(storedFirmware: String?, currentFirmware: String?) -> Bool {
        guard let stored = storedFirmware, let current = currentFirmware else { return false }
        return stored == current
    }

    /// Recorded only on a CONFIRMED clock whose 8-byte form drew no reply in the same exchange.
    static func shouldRecord(confirmed: Bool, legacyAcked: Bool, shortFormAcked: Bool) -> Bool {
        confirmed && legacyAcked && !shortFormAcked
    }
}

/// The SET_CLOCK bodies to write on a given attempt, WHOOP 4.0 only.
enum ClockSetForm: Equatable {
    case short        // [secs u32][0 u32]
    case legacy       // [secs u32][0 u32][0]
    case legacySubsec // [secs u32][subsec u32, 1/32768 s][0]: the shape the official app was captured sending

    static func forms(attempt: Int, legacyOnly: Bool) -> [ClockSetForm] {
        switch attempt {
        case 1:  return legacyOnly ? [.legacy] : [.short, .legacy]
        case 2:  return [.legacySubsec]
        default: return [.short, .legacy]
        }
    }

    func payload(at date: Date) -> [UInt8] {
        let t = max(0, date.timeIntervalSince1970)
        let secs = UInt32(clamping: Int64(t))
        let sub: UInt32 = self == .legacySubsec ? UInt32((t - t.rounded(.down)) * 32768) : 0
        func le(_ v: UInt32) -> [UInt8] { (0..<4).map { UInt8((v >> (8 * UInt32($0))) & 0xFF) } }
        return le(secs) + le(sub) + (self == .short ? [] : [0])
    }

    /// GET_CLOCK's body length is firmware-specific too (#120): `[0x00]` first, and the empty form only on a
    /// strap that has not answered `[0x00]` in this exchange.
    static func getPayload(attempt: Int, sawReply: Bool, legacyOnly: Bool) -> [UInt8] {
        attempt == 2 && !sawReply && !legacyOnly ? [] : [0x00]
    }
}
