import Foundation
import SoloEngine

// Demo animations (specs/04 "Gösterim animasyonu") from the synthetic bodies:
// one correct rep (two for two-sided drills), 10 frames a second.

public enum DemoGenerator {
    public static let frameMs = 100
    /// Valid reps one loop of each demo shows.
    public static let repsPerLoop: [String: Int] = [
        "slip_left": 1, "slip_right": 1, "slip": 2, "duck": 1, "bob_weave_left": 1, "bob_weave_right": 1,
        "lean_back": 1, "squat": 1, "pushup": 1, "reverse_lunge": 2, "jumping_jack": 1,
        "jump_squat": 1, "forward_lunge": 2, "side_lunge": 2, "knee_pushup": 1, "pike_pushup": 1, "chair_dips": 1,
        "skater": 2, "butt_kick": 2,
        // specs/04 "Ek hareketler" (T8.26)
        "teep": 1, "knee_strike": 1, "check": 1, "sumo_squat": 1, "curtsy_lunge": 2, "split_squat": 1, "good_morning": 1,
        "glute_bridge": 1, "donkey_kick": 1, "incline_pushup": 1, "decline_pushup": 1, "crunch": 1, "situp": 1, "leg_raise": 1,
        "mountain_climber": 2, "knee_drive": 2, "tuck_jump": 1, "burpee": 1,
        // equipment (specs/04 "Ekipmanlı hareketler", T8.37)
        "db_shoulder_press": 1, "db_curl": 1, "db_row": 1, "goblet_squat": 1, "db_rdl": 1,
        "band_row": 1, "band_chest_press": 1, "band_lateral_raise": 1, "band_squat": 1, "band_pulldown": 1,
        // holds (specs/04 "Tutuş hareketleri"): into the pose, hold, out; no reps
        "plank": 0, "side_plank": 0, "wall_sit": 0, "single_leg_balance": 0, "guard_hold": 0, "superman": 0,
    ]

    /// Demos made in the Movement Studio (specs/04, 09 "Gösterim"): the file is the source, one valid rep per loop.
    public static let recorded: Set<String> = []

    private static var options: SequenceOptions {
        SequenceOptions(fps: 1000 / Double(frameMs), leadInMs: 600, restMs: 500, leadOutMs: 500, farSideVisibility: 1)
    }

    /// Templates whose movement is mostly in depth get a side view too (specs/04 `extra`).
    public static let extraSideView: Set<String> = ["duck", "bob_weave_left", "bob_weave_right"]

    public static func sequence(_ id: String, view: CameraView = .front) -> LandmarkSequence? {
        let o = options
        func evade(_ p: EvaderParams, _ ms: Double = 900) -> SyntheticRep<EvaderParams> { SyntheticRep(p, durationMs: ms) }
        let dip = EvaderParams(kneeAngle: 110, torsoLean: 25)
        switch id {
        case "slip_left": return evaderSequence(exerciseId: id, reps: [evade(EvaderParams(slip: 28))], options: o)
        case "slip_right": return evaderSequence(exerciseId: id, reps: [evade(EvaderParams(slip: -28))], options: o)
        case "slip": return evaderSequence(exerciseId: id, reps: [evade(EvaderParams(slip: 28)), evade(EvaderParams(slip: -28))], options: o)
        case "duck":
            // down, a short hold at the bottom, back up
            let rest = EvaderParams(), deep = EvaderParams(kneeAngle: 100, torsoLean: 30)
            return keyframes(id, view: view, [(rest, 700), (deep, 600), (deep, 400), (rest, 600), (rest, 300)])
        case "bob_weave_left", "bob_weave_right":
            // a U: dip first, move under to the side, come up there, back to the center
            // (weaving before the dip is a fault)
            let side: Double = id == "bob_weave_left" ? 20 : -20
            let rest = EvaderParams()
            return keyframes(id, view: view, [(rest, 700), (dip, 500), (EvaderParams(slip: side, kneeAngle: 110, torsoLean: 25), 500),
                                               (EvaderParams(slip: side), 500), (rest, 600), (rest, 300)])
        case "lean_back":
            return fighterSequence(exerciseId: id, reps: [SyntheticRep(FighterParams(torsoLean: 32), durationMs: 1200)],
                                   start: FighterParams(kneeAngle: 175), options: o)
        case "squat": return squatSequence(view: .side, reps: [squatRep(kneeAngle: 90, durationMs: 2000)], options: o)
        case "pushup": return pushupSequence(reps: [SyntheticRep(PushupParams(elbowAngle: 80), durationMs: 1800)], options: o)
        case "reverse_lunge":
            return lungeSequence(reps: [LungeParams(kneeAngle: 90, backLeg: .right), LungeParams(kneeAngle: 90, backLeg: .left)]
                .map { SyntheticRep($0, durationMs: 2000) }, options: o)
        case "jumping_jack":
            return jackSequence(reps: [SyntheticRep(JackParams(armRaise: 175, legSpread: 0.25), durationMs: 900)], options: o)
        case "jump_squat":
            // down, jump, land
            let stand = Lifted(SquatParams(kneeAngle: 172, torsoLean: 5)), deep = Lifted(SquatParams(kneeAngle: 105, torsoLean: 30))
            return keyframes(id, view: .side, [(stand, 600), (deep, 700), (Lifted(SquatParams(kneeAngle: 178), lift: 0.25), 300),
                                               (stand, 300), (stand, 500)])
        case "forward_lunge":
            return lungeSequence(exerciseId: id, reps: [LungeParams(kneeAngle: 90, backLeg: .right), LungeParams(kneeAngle: 90, backLeg: .left)]
                .map { SyntheticRep($0, durationMs: 2000) }, options: o)
        case "side_lunge":
            return sideLungeSequence(reps: [SideLungeParams(kneeAngle: 100, side: .left), SideLungeParams(kneeAngle: 100, side: .right)]
                .map { SyntheticRep($0, durationMs: 2000) }, options: o)
        case "knee_pushup": return kneePushupSequence(reps: [SyntheticRep(KneePushupParams(elbowAngle: 80), durationMs: 1800)], options: o)
        case "pike_pushup": return pikePushupSequence(reps: [SyntheticRep(PikePushupParams(elbowAngle: 90), durationMs: 1800)], options: o)
        case "chair_dips": return dipSequence(reps: [SyntheticRep(DipParams(elbowAngle: 88), durationMs: 1800)], options: o)
        case "skater":
            return oneLegSequence(exerciseId: id, reps: [OneLegParams.skater(landingOn: .left), .skater(landingOn: .right)]
                .map { SyntheticRep($0, durationMs: 800) }, options: o)
        case "butt_kick":
            return oneLegSequence(exerciseId: id, reps: [OneLegParams.buttKick(.left), .buttKick(.right)]
                .map { SyntheticRep($0, durationMs: 600) }, options: o)
        case "teep":
            // lift the knee, push out, pull back
            let rest = OneLegParams(guardUp: true), chamber = OneLegParams(liftSide: .left, thigh: 85, kneeBend: 95, guardUp: true)
            return keyframes(id, view: .side, [(rest, 600), (chamber, 300), (OneLegParams(liftSide: .left, thigh: 85, kneeBend: 2, guardUp: true), 300),
                                               (chamber, 300), (rest, 400), (rest, 300)])
        case "knee_strike":
            let rest = OneLegParams(guardUp: true)
            return keyframes(id, view: .side, [(rest, 600), (OneLegParams(liftSide: .left, thigh: 100, kneeBend: 125, guardUp: true), 500),
                                               (rest, 500), (rest, 300)])
        case "check":
            let rest = OneLegParams(guardUp: true)
            let up = OneLegParams(liftSide: .left, thigh: 82, kneeBend: 75, thighOut: 35, guardUp: true)
            return keyframes(id, view: .front, [(rest, 600), (up, 600), (up, 300), (rest, 600), (rest, 300)])
        case "sumo_squat": return buildSequence(exerciseId: id, view: .front, start: SumoParams(), reps: [SyntheticRep(SumoParams(kneeAngle: 100), durationMs: 2000)], options: o)
        case "curtsy_lunge":
            return buildSequence(exerciseId: id, view: .front, start: CurtsyParams(),
                                 reps: [CurtsyParams(depth: 1, backLeg: .right), CurtsyParams(depth: 1, backLeg: .left)].map { SyntheticRep($0, durationMs: 2000) }, options: o)
        case "split_squat":
            return lungeSequence(exerciseId: id, reps: [SyntheticRep(LungeParams(kneeAngle: 90, backLeg: .right), durationMs: 2000)], options: o)
        case "good_morning":
            return buildSequence(exerciseId: id, view: .side, start: HingeParams(), reps: [SyntheticRep(HingeParams(hipAngle: 95, kneeAngle: 162), durationMs: 2200)], options: o)
        case "glute_bridge": return buildSequence(exerciseId: id, view: .side, start: BridgeParams(), reps: [SyntheticRep(BridgeParams(hipAngle: 172), durationMs: 1800)], options: o)
        case "donkey_kick":
            return buildSequence(exerciseId: id, view: .side, start: QuadrupedParams(), reps: [SyntheticRep(QuadrupedParams(kick: 90), durationMs: 1400)], options: o)
        case "incline_pushup":
            return buildSequence(exerciseId: id, view: .side, start: SlopePushupParams.incline(168), reps: [SyntheticRep(.incline(80), durationMs: 1800)], options: o)
        case "decline_pushup":
            return buildSequence(exerciseId: id, view: .side, start: SlopePushupParams.decline(168), reps: [SyntheticRep(.decline(80), durationMs: 1800)], options: o)
        case "crunch": return buildSequence(exerciseId: id, view: .side, start: SitupParams(), reps: [SyntheticRep(SitupParams(rise: 32), durationMs: 1400)], options: o)
        case "situp": return buildSequence(exerciseId: id, view: .side, start: SitupParams(), reps: [SyntheticRep(SitupParams(rise: 75), durationMs: 2000)], options: o)
        case "leg_raise": return buildSequence(exerciseId: id, view: .side, start: LegRaiseParams(), reps: [SyntheticRep(LegRaiseParams(raise: 85), durationMs: 2200)], options: o)
        case "mountain_climber":
            return buildSequence(exerciseId: id, view: .side, start: ClimberParams(),
                                 reps: [ClimberParams(drive: 85, driveSide: .left), ClimberParams(drive: 85, driveSide: .right)].map { SyntheticRep($0, durationMs: 700) }, options: o)
        case "knee_drive":
            return oneLegSequence(exerciseId: id, reps: [OneLegParams.kneeDrive(.left), .kneeDrive(.right)].map { SyntheticRep($0, durationMs: 600) }, options: o)
        case "tuck_jump":
            let stand = Lifted(TuckParams()), dip = Lifted(TuckParams(thigh: 25, kneeBend: 50))
            return keyframes(id, view: .front, [(stand, 600), (dip, 300), (Lifted(TuckParams(thigh: 85, kneeBend: 110), lift: 0.35), 300),
                                                (dip, 300), (stand, 400), (stand, 300)])
        case "burpee": return buildSequence(exerciseId: id, view: .side, start: BurpeeParams(), reps: [SyntheticRep(BurpeeParams(phase: 1), durationMs: 2600)], options: o)
        case "plank":
            return keyframes(id, view: .side, [(PlankParams.floor, 600), (PlankParams(), 600), (PlankParams(), 3600), (.floor, 600), (.floor, 600)])
        case "side_plank":
            return keyframes(id, view: .front, [(SidePlankParams.floor, 600), (SidePlankParams(), 700), (SidePlankParams(), 3600), (.floor, 700),
                                                (.floor, 600)])
        case "wall_sit":
            let stand = SquatParams.wallSit(176), sit = SquatParams.wallSit(90)
            return keyframes(id, view: .side, [(stand, 600), (sit, 800), (sit, 3600), (stand, 800), (stand, 600)])
        case "single_leg_balance":
            let stand = OneLegParams(), up = OneLegParams.balance(.left)
            return keyframes(id, view: .front, [(stand, 600), (up, 500), (up, 3600), (stand, 500), (stand, 600)])
        case "guard_hold":
            return keyframes(id, view: .front, [(GuardParams(up: 0), 600), (GuardParams(), 500), (GuardParams(), 3600), (GuardParams(up: 0), 500),
                                                (GuardParams(up: 0), 600)])
        case "superman":
            return keyframes(id, view: .side, [(SupermanParams(), 600), (SupermanParams(lift: 1), 700), (SupermanParams(lift: 1), 3600),
                                               (SupermanParams(), 700), (SupermanParams(), 600)])
        default:
            guard let m = EquippedParams.moves[id] else { return nil }
            return buildSequence(exerciseId: id, view: m.view, start: m.start, reps: [SyntheticRep(m.full, durationMs: 2000)], options: o)
        }
    }

    /// A path through poses: each pose is reached after its duration, eased, from the previous one.
    private static func keyframes<P: SyntheticPose>(_ id: String, view: CameraView, _ path: [(P, Double)]) -> LandmarkSequence {
        var frames: [Frame] = []
        var t = 0.0
        let step = Double(frameMs)
        var from = path[0].0
        for (to, ms) in path {
            let n = Int((ms / step).rounded())
            for i in 0..<n {
                let s = (1 - cos(Double.pi * Double(i + 1) / Double(n))) / 2
                frames.append(toFrame(P.lerp(from, to, s).body, FrameOptions(view: view, facing: .right, t: t, farSideVisibility: 1)))
                t += step
            }
            from = to
        }
        return LandmarkSequence(formatVersion: 1, skeleton: .mediapipe33, exerciseId: id, source: .synthetic,
                                view: view, fps: 1000 / step, labels: nil, frames: frames, hasWorld: true)
    }

    public static func demo(_ id: String) -> ExerciseDemo? {
        guard let seq = sequence(id) else { return nil }
        func points(_ seq: LandmarkSequence) -> [[LandmarkName: GuidePoint]] {
            seq.frames.map { f in
                Dictionary(uniqueKeysWithValues: ExerciseDemo.joints.map { n in (n, GuidePoint(x: f[image: n].x, y: f[image: n].y)) })
            }
        }
        let extra = extraSideView.contains(id) ? sequence(id, view: .side).map { ExerciseDemo.Extra(view: .side, frames: points($0)) } : nil
        // rounded as stored, so the file and the generator agree
        let demo = ExerciseDemo(exercise: id, view: seq.view ?? .front, aspect: 1, frameMs: frameMs, frames: points(seq), extra: extra)
        return try? ExerciseDemo.parse(JSONValue.parse(demo.json.serialized()))
    }
}
