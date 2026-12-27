import SoloEngine
import SwiftUI

// H1's parts (specs/12).

extension Workout {
    /// The move that stands for the workout: one the user can pick, an eskiv when it trains reflexes, else its first.
    var figureMove: String {
        if let pick = choices.first?.from.last { return pick }
        let first = blocks.lazy.compactMap(\.exerciseId).first
        if blocks.contains(where: { $0.kind == "reflex" }), !ExerciseCatalog.techniqueIds.contains(first ?? "") { return "slip" }
        return first ?? "guard_hold"
    }
}

/// H1 (1): the name beside a large figure, the strip of blocks and the page's one main button.
struct TodayHero: SwiftUI.View {
    let suggestion: HomeSuggestion
    let isFirst: Bool
    let width: CGFloat
    let start: () -> Void

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 18) {
            ZStack(alignment: .topLeading) {
                MoveFigure(id: suggestion.figureMove)
                    .frame(width: width * 0.72, height: 380)
                    .background { RetroStripes().frame(width: width * 0.8, height: 300) }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .offset(x: width * 0.1)
                VStack(alignment: .leading, spacing: 4) {
                    Text("home.today").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted)
                    DisplayTitle(text: suggestion.title, width: width * 0.5)
                    if let minutes = suggestion.minutes {
                        Text("list.workout.minutes \(minutes)").font(.headline).padding(.top, 14)
                    }
                    Text(isFirst ? "home.today.first" : "home.today.again").font(.subheadline).foregroundStyle(Theme.muted)
                        .frame(maxWidth: width * 0.42, alignment: .leading)
                }
            }
            if case .workout(let w) = suggestion { WorkoutStrip(workout: w) }
            Button(action: start) { Label("home.start", systemImage: "play.fill") }
                .buttonStyle(AccentButtonStyle(wide: true))
        }
    }
}

/// The workout at a glance: a part per block, as wide as it is long.
struct WorkoutStrip: SwiftUI.View {
    enum Kind { case easy, moves, reflex }
    struct Part { var kind: Kind, minutes: Int }
    let workout: Workout

    static func parts(_ w: Workout) -> [Part] {
        w.blocks.map { b in
            let kind: Kind = switch b {
            case .guided where b.isGuidedMoves: .moves
            case .warmup, .guided: .easy
            case .reflex: .reflex
            case .technique, .conditioning: .moves
            }
            return Part(kind: kind, minutes: UserWorkout.estimatedMinutes([b]))
        }
    }

    private static func color(_ k: Kind) -> Color {
        switch k {
        case .easy: Theme.faint
        case .moves: Theme.second
        case .reflex: Theme.accent
        }
    }

    var body: some SwiftUI.View {
        let parts = Self.parts(workout)
        let moves = parts.filter { $0.kind == .moves }.count
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geo in
                let gap: CGFloat = 3, total = CGFloat(max(1, parts.map(\.minutes).reduce(0, +)))
                let room = max(0, geo.size.width - gap * CGFloat(max(0, parts.count - 1)))
                HStack(spacing: gap) {
                    ForEach(parts.indices, id: \.self) { i in
                        Capsule().fill(Self.color(parts[i].kind)).frame(width: room * CGFloat(parts[i].minutes) / total)
                    }
                }
            }
            .frame(height: 8)
            .accessibilityElement()
            .accessibilityLabel(Text("home.strip.accessibility \(parts.count)"))
            // side by side when it fits, else under each other
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { legend(parts, moves) }
                VStack(alignment: .leading, spacing: 4) { legend(parts, moves) }
            }
            .font(.footnote).foregroundStyle(Theme.muted)
        }
    }

    @ViewBuilder private func legend(_ parts: [Part], _ moves: Int) -> some SwiftUI.View {
        if parts.contains(where: { $0.kind == .easy }) { entry("home.strip.easy", .easy) }
        if moves > 0 { entry("mine.moves \(moves)", .moves) }
        if parts.contains(where: { $0.kind == .reflex }) { entry("home.reflex", .reflex) }
    }

    private func entry(_ text: LocalizedStringKey, _ kind: Kind) -> some SwiftUI.View {
        HStack(spacing: 6) {
            Circle().fill(Self.color(kind)).frame(width: 8, height: 8).accessibilityHidden(true)
            Text(text).lineLimit(1)
        }
        .fixedSize()
    }
}

/// H1 (2): the last set's median large, and each of its cues as a bar.
struct ReflexCard: SwiftUI.View {
    let last: ProgressStats.LastReflex?
    let minutes: Int
    /// nil when today's workout above is the reflex one: it is started there.
    let start: (() -> Void)?

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(title: "home.reflex")
                if let level = last?.level { Text("reflex.level \(level)").font(.subheadline).foregroundStyle(Theme.muted).fixedSize() }
            }
            if let last, let median = last.medianMs {
                HStack(alignment: .top, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(verbatim: "\(median)").font(.display(72)).fixedSize()
                            Text("home.reflex.ms").font(.callout.weight(.semibold))
                        }
                        .frame(height: 64)
                        Text("home.reflex.last").font(.footnote).foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: 140, alignment: .leading)
                    VStack(alignment: .leading, spacing: 6) {
                        ReactionBars(reactions: last.reactions, median: median).frame(height: 64)
                        Text("home.reflex.cues \(last.reactions.count)").font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if let start {
                Button(action: start) { Label("home.reflex.start \(minutes)", systemImage: "play.fill") }
                    .buttonStyle(QuietButtonStyle(wide: true))
            }
        }
        .card()
    }
}

/// One bar per cue, from zero; a cue without a reaction time is a short faint one.
struct ReactionBars: SwiftUI.View {
    let reactions: [Int?]
    let median: Int

    /// The bar nearest to the median (the first of equals).
    static func nearest(_ reactions: [Int?], to median: Int) -> Int? {
        reactions.indices.filter { reactions[$0] != nil }.min { abs(reactions[$0]! - median) < abs(reactions[$1]! - median) }
    }

    var body: some SwiftUI.View {
        let top = CGFloat(max(1, reactions.compactMap { $0 }.max() ?? 1)), marked = Self.nearest(reactions, to: median)
        GeometryReader { geo in
            let gap: CGFloat = reactions.count > 20 ? 2 : 4
            HStack(alignment: .bottom, spacing: gap) {
                ForEach(reactions.indices, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(i == marked ? Theme.accent : Theme.faint.opacity(reactions[i] == nil ? 0.5 : 1))
                        .frame(maxWidth: .infinity)
                        .frame(height: reactions[i].map { max(4, geo.size.height * CGFloat($0) / top) } ?? 4)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// A workout as a row: its figure, its name and a line of facts.
struct WorkoutRow<Facts: SwiftUI.View>: SwiftUI.View {
    let name: String
    let move: String?
    var dimmed = false
    @ViewBuilder let facts: Facts

    var body: some SwiftUI.View {
        HStack(spacing: 16) {
            ZStack { if let move { MoveFigure(id: move) } }.frame(width: 60, height: 68)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: name).font(.headline).multilineTextAlignment(.leading)
                HStack(spacing: 12) { facts }.font(.subheadline).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
            if !dimmed { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted).accessibilityHidden(true) }
        }
        .padding(.vertical, 4)
        .opacity(dimmed ? 0.7 : 1)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(dimmed ? [] : .isButton)
    }
}
