// specs/04 `hold` type: the hold condition's state over time. Entering takes
// `enterMs` of the condition without a break; a break shorter than `graceMs`
// does not end the hold; the held time runs from HOLD_STARTED to the start of
// the break that ended it.

public enum HoldState: String, Sendable, Equatable {
    case out = "OUT"
    case entering = "ENTERING"
    case holding = "HOLDING"
}

public enum HoldTransition: Sendable, Equatable {
    case started
    /// The hold ended; `heldMs` runs to the start of the break.
    case ended(heldMs: Double)
}

public struct HoldTracker: Sendable, Equatable {
    public let definition: HoldDefinition
    public private(set) var state: HoldState = .out
    private var enteringSince: Double?
    /// When the current hold started (HOLD_STARTED).
    public private(set) var startedAt: Double?
    /// When the condition broke during the current hold, if it has not come back yet.
    public private(set) var brokenSince: Double?

    public init(_ definition: HoldDefinition) {
        self.definition = definition
    }

    /// Held time of the hold in progress at `t` (the break so far does not count once it ends the hold).
    public func heldMs(at t: Double) -> Double? {
        guard state == .holding, let start = startedAt else { return nil }
        return Swift.max(0, t - start)
    }

    public mutating func push(_ t: Double, holds: Bool) -> HoldTransition? {
        switch state {
        case .out:
            guard holds else { return nil }
            state = .entering
            enteringSince = t
            return enter(t)
        case .entering:
            guard holds else {
                state = .out
                enteringSince = nil
                return nil
            }
            return enter(t)
        case .holding:
            if holds {
                brokenSince = nil
                return nil
            }
            let since = brokenSince ?? t
            brokenSince = since
            guard t - since >= Double(definition.graceMs) else { return nil }
            let held = Swift.max(0, since - (startedAt ?? since))
            reset()
            return .ended(heldMs: held)
        }
    }

    private mutating func enter(_ t: Double) -> HoldTransition? {
        guard let since = enteringSince, t - since >= Double(definition.enterMs) else { return nil }
        state = .holding
        enteringSince = nil
        startedAt = t
        brokenSince = nil
        return .started
    }

    /// A new set: the hold in progress ends without an event.
    public mutating func reset() {
        state = .out
        enteringSince = nil
        startedAt = nil
        brokenSince = nil
    }
}
