import SwiftUI
import UIKit

struct CompanionMomoSprite: View {
    enum Motion: Int, CaseIterable {
        case idle = 0
        case runningRight = 1
        case runningLeft = 2
        case waving = 3
        case jumping = 4
        case waiting = 6
        case working = 7

        var frameDurations: [Double] {
            switch self {
            case .idle: [0.28, 0.11, 0.11, 0.14, 0.14, 0.32]
            case .runningRight, .runningLeft: [0.12, 0.12, 0.12, 0.12, 0.12, 0.12, 0.12, 0.22]
            case .waving: [0.14, 0.14, 0.14, 0.28]
            case .jumping: [0.14, 0.14, 0.14, 0.14, 0.28]
            case .waiting: [0.15, 0.15, 0.15, 0.15, 0.15, 0.26]
            case .working: [0.12, 0.12, 0.12, 0.12, 0.12, 0.22]
            }
        }

        func frame(at elapsed: Double) -> Int {
            let durations = frameDurations
            var cursor = max(0, elapsed).truncatingRemainder(dividingBy: durations.reduce(0, +))
            for (index, duration) in durations.enumerated() {
                if cursor < duration { return index }
                cursor -= duration
            }
            return durations.count - 1
        }
    }

    let motion: Motion
    let elapsed: Double

    init(motion: Motion = .idle, elapsed: Double = 0) {
        self.motion = motion
        self.elapsed = elapsed
    }

    init(at date: Date, reduceMotion: Bool, reaction: CompanionReaction?, restingMotion: Motion = .idle) {
        if reduceMotion {
            self.init()
        } else if let reaction {
            let motion: Motion = reaction.kind == .wave ? .waving : .jumping
            let elapsed = date.timeIntervalSince(reaction.startedAt)
            if elapsed >= 0, elapsed < motion.frameDurations.reduce(0, +) {
                self.init(motion: motion, elapsed: elapsed)
            } else {
                self.init(motion: restingMotion, elapsed: date.timeIntervalSinceReferenceDate)
            }
        } else {
            self.init(motion: restingMotion, elapsed: date.timeIntervalSinceReferenceDate)
        }
    }

    var body: some View {
        if let frames = Self.frames[motion], let frame = frames[motion.frame(at: elapsed)] {
            Image(uiImage: frame)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .accessibilityHidden(true)
        }
    }

    private static let frames: [Motion: [UIImage?]] = {
        guard let atlas = UIImage(named: "MomoAtlas")?.cgImage,
              atlas.width == 1536, atlas.height == 2288 else { return [:] }
        return Dictionary(uniqueKeysWithValues: Motion.allCases.map { motion in
            let frames = motion.frameDurations.indices.map { column in
                // The shared horizontal inset keeps the original center and foot registration.
                let frame = CGRect(x: column * 192 + 18, y: motion.rawValue * 208, width: 156, height: 208)
                return atlas.cropping(to: frame).map { UIImage(cgImage: $0) }
            }
            return (motion, frames)
        })
    }()
}
