import QuartzCore

/// When a screen cue is actually seen (specs/05 "İşaret kanalı"): the cue goes up in the first display frame presented
/// at or after its planned time, and that frame's presentation time is its `t_cue`. Times are host ms (specs/02).
@MainActor protocol CueFrames: AnyObject {
    /// Calls `body` with the presentation time of the first frame at or after `atMs`, while that frame is prepared.
    func show(atMs: Double, _ body: @escaping @MainActor (Double) -> Void)
    func cancelAll()
    /// Clock-driven frames (tests, the fake camera): run what is due by `nowMs`. The display needs no polling.
    func poll(nowMs: Double)
}

/// The screen's refresh: a display link runs only while a cue waits. `targetTimestamp` is on the host clock
/// (`CACurrentMediaTime`, like `mach_absolute_time`), the base of frames and cues.
@MainActor final class DisplayLinkCueFrames: NSObject, CueFrames {
    private var pending: [(at: Double, body: @MainActor (Double) -> Void)] = []
    private var link: CADisplayLink?

    func show(atMs: Double, _ body: @escaping @MainActor (Double) -> Void) {
        pending.append((atMs, body))
        guard link == nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(frame(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
    }

    @objc private func frame(_ l: CADisplayLink) {
        let presented = l.targetTimestamp * 1000
        let due = pending.filter { $0.at <= presented }
        pending.removeAll { $0.at <= presented }
        for d in due { d.body(presented) }
        if pending.isEmpty { stop() }
    }

    func cancelAll() {
        pending = []
        stop()
    }

    func poll(nowMs: Double) {}

    private func stop() {
        link?.invalidate()
        link = nil
    }
}

/// Frames on the session clock: a due cue shows at the poll's time.
@MainActor final class ClockCueFrames: CueFrames {
    private var pending: [(at: Double, body: @MainActor (Double) -> Void)] = []

    func show(atMs: Double, _ body: @escaping @MainActor (Double) -> Void) { pending.append((atMs, body)) }
    func cancelAll() { pending = [] }

    func poll(nowMs: Double) {
        let due = pending.filter { $0.at <= nowMs }
        pending.removeAll { $0.at <= nowMs }
        for d in due { d.body(nowMs) }
    }
}
