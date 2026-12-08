import AVFoundation
import SwiftUI

extension Color {
    static let flyMeAccent = Color(red: 0.66, green: 0.74, blue: 1)
}

struct AuroraBackground: View {
    var body: some View {
        Rectangle()
            .fill(.background)
            .overlay {
                LinearGradient(colors: [.indigo.opacity(0.16), .clear],
                               startPoint: .top, endPoint: .bottom)
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

private struct TopSafeAreaInsetKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    var topSafeAreaInset: CGFloat {
        get { self[TopSafeAreaInsetKey.self] }
        set { self[TopSafeAreaInsetKey.self] = newValue }
    }
}

struct TopStatusBarBlur: View {
    @Environment(\.topSafeAreaInset) private var topSafeAreaInset
    let isVisible: Bool

    var body: some View {
        let fadeLength: CGFloat = 64
        let chromeHeight = topSafeAreaInset + fadeLength
        let fadeStart = topSafeAreaInset / max(chromeHeight, 1)

        Rectangle()
            .fill(.thinMaterial)
            .frame(maxWidth: .infinity)
            .frame(height: chromeHeight)
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0),
                        .init(color: .black, location: fadeStart),
                        .init(color: .black.opacity(0.82), location: min(0.72, fadeStart + 0.14)),
                        .init(color: .black.opacity(0.34), location: 0.9),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea(.container, edges: .top)
            .opacity(isVisible ? 1 : 0)
            .animation(.easeOut(duration: 0.2), value: isVisible)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct GlassCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial, in: .rect(cornerRadius: 22))
    }
}

struct PageHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.largeTitle.weight(.semibold))
            .lineLimit(2)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 16)
            .padding(.bottom, 6)
    }
}

struct PageActions<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder let content: Content

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        layout { content }
    }
}

struct PageAction: View {
    let title: String
    let symbol: String
    var prominent = false
    var accent = Color.flyMeAccent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(prominent ? Color.black : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .tint(prominent ? accent : .white.opacity(0.12))
        .controlSize(.regular)
    }
}

struct CheckInSuccessView: View {
    let kind: CheckInKind
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("discreetMode") private var discreetMode = true
    @AppStorage("soundEffects") private var soundEffects = true
    @State private var revealed = false
    @State private var orbiting = false
    @State private var countdown = 1.0

    var body: some View {
        ZStack {
            AuroraBackground()

            Circle()
                .fill(kind.tint.opacity(0.3))
                .frame(width: 420, height: 420)
                .blur(radius: 80)
                .scaleEffect(revealed ? 1.15 : 0.25)
                .opacity(revealed ? 1 : 0)

            Circle()
                .fill(.purple.opacity(0.18))
                .frame(width: 340, height: 340)
                .blur(radius: 100)
                .offset(x: orbiting ? 140 : -120, y: orbiting ? -260 : 260)

            SuccessParticleField(color: kind.tint, expanded: revealed, rotating: orbiting)

            VStack(spacing: 28) {
                Spacer()

                ZStack {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .stroke(kind.tint.opacity(0.28 - Double(index) * 0.06), lineWidth: 1)
                            .frame(width: CGFloat(154 + index * 52), height: CGFloat(154 + index * 52))
                            .scaleEffect(revealed ? 1 : 0.35)
                            .opacity(revealed ? 1 : 0)
                            .animation(reduceMotion ? nil : .spring(duration: 1.15, bounce: 0.12).delay(Double(index) * 0.08),
                                       value: revealed)
                    }

                    Circle()
                        .fill(kind.tint.opacity(0.16))
                        .frame(width: 132, height: 132)
                        .glassEffect(.regular.tint(kind.tint.opacity(0.22)), in: .circle)
                        .shadow(color: kind.tint.opacity(0.55), radius: 40)

                    Image(systemName: isDiscreetSensitive ? "checkmark.shield.fill" : kind.symbol)
                        .font(.system(size: 48, weight: .semibold))
                        .symbolEffect(.bounce, value: revealed)
                        .symbolEffectsRemoved(reduceMotion)
                        .foregroundStyle(.white)
                }
                .scaleEffect(revealed ? 1 : 0.2)
                .rotationEffect(.degrees(revealed ? 0 : -18))

                Text(isDiscreetSensitive ? "已记录" : "\(kind.title) · 已记录")
                    .font(.title.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .opacity(revealed ? 1 : 0)

                if !reduceMotion {
                    ProgressView(value: countdown)
                        .tint(kind.tint)
                        .frame(width: 104)
                        .accessibilityHidden(true)
                }

                Spacer()

                Button {
                    onDone()
                } label: {
                    Text("完成")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }
                .buttonStyle(.glassProminent)
                .tint(kind.tint)
                .padding(.horizontal, 28)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : 24)
                .safeAreaPadding(.bottom, 8)
            }
            .padding(.vertical, 32)
        }
        .preferredColorScheme(.dark)
        .task {
            if soundEffects { SuccessSoundPlayer.shared.play(for: kind) }
            withAnimation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.26)) {
                revealed = true
            }
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 5).repeatForever(autoreverses: true)) {
                    orbiting = true
                }
                withAnimation(.linear(duration: 1.8)) { countdown = 0 }
            }
            do {
                try await Task.sleep(for: .seconds(1.8))
            } catch {
                return
            }
            onDone()
        }
    }

    private var isDiscreetSensitive: Bool {
        discreetMode && kind.isSensitive
    }

}

struct ScoreCareView: View {
    let alert: ScoreAlert
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var breathing = false
    @State private var drifting = false

    var body: some View {
        ZStack {
            AuroraBackground()

            Circle()
                .fill(alert.band.tint.opacity(0.28))
                .frame(width: 440, height: 440)
                .blur(radius: 90)
                .scaleEffect(breathing ? 1.16 : 0.82)
                .opacity(breathing ? 0.85 : 0.48)

            Circle()
                .fill(.purple.opacity(0.2))
                .frame(width: 320, height: 320)
                .blur(radius: 100)
                .offset(x: drifting ? 150 : -130, y: drifting ? -250 : 280)

            SuccessParticleField(color: alert.band.tint, expanded: revealed, rotating: drifting)

            VStack(spacing: 24) {
                Spacer()

                ZStack {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .stroke(alert.band.tint.opacity(0.3 - Double(index) * 0.07), lineWidth: 1.5)
                            .frame(width: CGFloat(152 + index * 54), height: CGFloat(152 + index * 54))
                            .scaleEffect(breathing ? 1.08 : 0.88)
                            .animation(
                                reduceMotion ? .none : .easeInOut(duration: 2.6).repeatForever(autoreverses: true).delay(Double(index) * 0.12),
                                value: breathing
                            )
                    }

                    Circle()
                        .fill(alert.band.tint.opacity(0.15))
                        .frame(width: 132, height: 132)
                        .glassEffect(.regular.tint(alert.band.tint.opacity(0.2)), in: .circle)
                        .shadow(color: alert.band.tint.opacity(0.5), radius: 42)

                    Image(systemName: alert.band.symbol)
                        .font(.system(size: 48, weight: .semibold))
                        .foregroundStyle(.white)
                        .symbolEffect(.breathe, options: .repeating, isActive: !reduceMotion)
                }
                .scaleEffect(revealed ? 1 : 0.35)
                .opacity(revealed ? 1 : 0)

                Text("最近的节奏有些波动")
                    .font(.title.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .opacity(revealed ? 1 : 0)

                scoreValue("\(alert.currentScore)", label: alert.band.title, color: alert.band.tint)
                    .opacity(revealed ? 1 : 0)

                Spacer()

                Button {
                    onDone()
                } label: {
                    Text("完成")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }
                .buttonStyle(.glassProminent)
                .tint(alert.band.tint)
                .padding(.horizontal, 28)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : 20)
            }
            .padding(.vertical, 32)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.18)) {
                revealed = true
            }
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                breathing = true
            }
            withAnimation(.easeInOut(duration: 6).repeatForever(autoreverses: true)) {
                drifting = true
            }
        }
    }

    private func scoreValue(_ value: String, label: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.title2.weight(.semibold).monospacedDigit())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(width: 126)
        .padding(.vertical, 13)
        .glassEffect(.regular.tint(color.opacity(0.1)), in: .rect(cornerRadius: 20))
    }
}

@MainActor
private final class SuccessSoundPlayer {
    static let shared = SuccessSoundPlayer()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let sampleRate = 44_100.0
    private lazy var format = AVAudioFormat(
        standardFormatWithSampleRate: sampleRate,
        channels: 1
    )!

    private init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        player.volume = 0.72
    }

    func play(for kind: CheckInKind) {
        guard let buffer = makeBuffer(for: kind) else { return }

        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        if !engine.isRunning {
            try? engine.start()
        }

        player.stop()
        player.scheduleBuffer(buffer, at: nil)
        player.play()
    }

    private func makeBuffer(for kind: CheckInKind) -> AVAudioPCMBuffer? {
        let frequencies: [Double] = switch kind {
        case .urge: [440, 523.25]
        case .redirected: [523.25, 659.25, 783.99]
        case .masturbation: [392, 493.88]
        case .intimacy: [523.25, 659.25]
        case .explicitContent: [349.23, 440]
        case .nocturnalEmission: [440, 587.33]
        }

        let noteDuration = 0.12
        let gapDuration = 0.025
        let totalDuration = Double(frequencies.count) * noteDuration
            + Double(max(frequencies.count - 1, 0)) * gapDuration
        let frameCount = AVAudioFrameCount(totalDuration * sampleRate)

        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let samples = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = frameCount

        for frame in 0..<Int(frameCount) {
            let time = Double(frame) / sampleRate
            let segmentDuration = noteDuration + gapDuration
            let noteIndex = min(Int(time / segmentDuration), frequencies.count - 1)
            let timeInSegment = time - Double(noteIndex) * segmentDuration

            guard timeInSegment < noteDuration else {
                samples[frame] = 0
                continue
            }

            let attack = min(timeInSegment / 0.018, 1)
            let release = min((noteDuration - timeInSegment) / 0.055, 1)
            let envelope = sin(.pi * min(attack, release) / 2)
            let phase = 2 * Double.pi * frequencies[noteIndex] * timeInSegment
            let tone = sin(phase) + 0.18 * sin(phase * 2)
            samples[frame] = Float(tone * envelope * 0.14)
        }

        return buffer
    }
}

private struct SuccessParticleField: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let color: Color
    let expanded: Bool
    let rotating: Bool

    var body: some View {
        ZStack {
            ForEach(0..<18, id: \.self) { index in
                let angle = Double(index) / 18 * Double.pi * 2
                let radius = CGFloat(125 + (index % 4) * 28)

                Circle()
                    .fill(index.isMultiple(of: 3) ? .white : color)
                    .frame(width: CGFloat(4 + index % 4), height: CGFloat(4 + index % 4))
                    .blur(radius: index.isMultiple(of: 2) ? 0.5 : 2)
                    .shadow(color: color, radius: 8)
                    .offset(
                        x: expanded ? cos(angle) * radius : 0,
                        y: expanded ? sin(angle) * radius : 0
                    )
                    .opacity(expanded ? 0.75 : 0)
                    .animation(
                        reduceMotion ? nil : .spring(duration: 1.2, bounce: 0.18).delay(Double(index) * 0.018),
                        value: expanded
                    )
            }
        }
        .rotationEffect(.degrees(rotating ? 22 : -12))
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}
