import AVFoundation
import SwiftUI
import UIKit

// MARK: - Appearance Preference

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: Self { self }

    var title: String {
        switch self {
        case .system: "跟随系统"
        case .light: "浅色"
        case .dark: "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

// MARK: - Design System Tokens (ui-ux-pro-max)

enum FlyMeSpace {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
}

enum FlyMeRadius {
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 22
    static let xl: CGFloat = 24
    static let hero: CGFloat = 28
}

enum CardElevation {
    case subtle
    case standard
    case elevated
}

// MARK: - Adaptive Light / Dark Palette

extension Color {
    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    static let flyMeAccent = adaptive(
        light: UIColor(red: 0.20, green: 0.35, blue: 0.86, alpha: 1),
        dark: UIColor(red: 0.56, green: 0.69, blue: 1.0, alpha: 1)
    )

    static let flyMeMint = adaptive(
        light: UIColor(red: 0.05, green: 0.54, blue: 0.45, alpha: 1),
        dark: UIColor(red: 0.36, green: 0.85, blue: 0.74, alpha: 1)
    )

    static let flyMePink = adaptive(
        light: UIColor(red: 0.82, green: 0.21, blue: 0.49, alpha: 1),
        dark: UIColor(red: 0.98, green: 0.56, blue: 0.76, alpha: 1)
    )

    static let flyMeCanvas = adaptive(
        light: UIColor(red: 0.942, green: 0.952, blue: 0.976, alpha: 1),
        dark: UIColor(red: 0.036, green: 0.043, blue: 0.074, alpha: 1)
    )

    static let flyMeSurface = adaptive(
        light: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.92),
        dark: UIColor(red: 0.098, green: 0.110, blue: 0.172, alpha: 0.74)
    )

    static let flyMeElevatedSurface = adaptive(
        light: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.96),
        dark: UIColor(red: 0.118, green: 0.132, blue: 0.204, alpha: 0.82)
    )

    static let flyMeSubtleFill = adaptive(
        light: UIColor(red: 0.07, green: 0.11, blue: 0.24, alpha: 0.052),
        dark: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.082)
    )

    static let flyMeHairline = adaptive(
        light: UIColor(red: 0.07, green: 0.11, blue: 0.24, alpha: 0.105),
        dark: UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.115)
    )

    static let flyMeCardShadow = adaptive(
        light: UIColor(red: 0.11, green: 0.16, blue: 0.30, alpha: 0.075),
        dark: UIColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.30)
    )

    static let flyMeSilverRank = adaptive(
        light: UIColor(red: 0.38, green: 0.43, blue: 0.51, alpha: 1),
        dark: UIColor(red: 0.78, green: 0.82, blue: 0.88, alpha: 1)
    )
}

struct AuroraBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    var accent: Color = .flyMeAccent

    var body: some View {
        let isDark = colorScheme == .dark
        ZStack {
            Color.flyMeCanvas

            RadialGradient(
                colors: [
                    accent.opacity(isDark ? 0.24 : 0.12),
                    accent.opacity(isDark ? 0.06 : 0.025),
                    .clear
                ],
                center: UnitPoint(x: 0.16, y: 0.02),
                startRadius: 12,
                endRadius: 430
            )

            RadialGradient(
                colors: [
                    Color.flyMeAccent.opacity(isDark ? 0.11 : 0.06),
                    .clear
                ],
                center: UnitPoint(x: 0.90, y: 0.20),
                startRadius: 10,
                endRadius: 340
            )

            RadialGradient(
                colors: [
                    accent.opacity(isDark ? 0.09 : 0.045),
                    .clear
                ],
                center: UnitPoint(x: 0.20, y: 0.90),
                startRadius: 12,
                endRadius: 360
            )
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

// MARK: - Modular Surface System

struct GlassCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var tint: Color? = nil
    var padding: CGFloat = FlyMeSpace.lg
    var cornerRadius: CGFloat = FlyMeRadius.xl
    var elevation: CardElevation = .standard
    let content: Content

    init(
        tint: Color? = nil,
        padding: CGFloat = FlyMeSpace.lg,
        cornerRadius: CGFloat = FlyMeRadius.xl,
        elevation: CardElevation = .standard,
        @ViewBuilder content: () -> Content
    ) {
        self.tint = tint
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.elevation = elevation
        self.content = content()
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let surface = elevation == .elevated ? Color.flyMeElevatedSurface : Color.flyMeSurface
        let shadowRadius: CGFloat = switch elevation {
        case .subtle: isDark ? 8 : 6
        case .standard: isDark ? 14 : 12
        case .elevated: isDark ? 20 : 18
        }
        let shadowY: CGFloat = switch elevation {
        case .subtle: 2
        case .standard: isDark ? 6 : 4
        case .elevated: isDark ? 10 : 7
        }

        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(surface)
                    if let tint {
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    tint.opacity(isDark ? (elevation == .elevated ? 0.16 : 0.11) : (elevation == .elevated ? 0.085 : 0.055)),
                                    tint.opacity(isDark ? 0.025 : 0.01),
                                    .clear
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    }
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: isDark
                            ? [
                                (tint ?? .white).opacity(tint == nil ? (elevation == .elevated ? 0.22 : 0.16) : (elevation == .elevated ? 0.34 : 0.24)),
                                .white.opacity(0.065),
                                .white.opacity(0.025)
                            ]
                            : [
                                (tint ?? .white).opacity(tint == nil ? 0.92 : 0.32),
                                Color.black.opacity(0.06),
                                Color.black.opacity(0.045)
                            ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: elevation == .elevated ? 1.0 : 0.85
                )
            }
            .shadow(color: .flyMeCardShadow, radius: shadowRadius, y: shadowY)
    }
}

struct FlyMeCardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SectionLabel: View {
    let title: String
    var detail: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: FlyMeSpace.sm) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, FlyMeSpace.xs)
        .padding(.top, FlyMeSpace.xs)
    }
}

struct FilterChip: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    var count: Int? = nil
    let tint: Color
    let selected: Bool
    var fullWidth = false
    let action: () -> Void

    var body: some View {
        let isDark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: FlyMeRadius.sm, style: .continuous)

        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(selected ? .white : tint)
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if fullWidth {
                    Spacer(minLength: 2)
                }
                if let count {
                    Text(count.formatted())
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .opacity(selected ? 0.92 : 0.72)
                        .contentTransition(.numericText())
                }
            }
            .foregroundStyle(selected ? .white : .primary)
            .padding(.horizontal, 11)
            .frame(minHeight: 36)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background {
                if selected {
                    shape.fill(
                        LinearGradient(
                            colors: [
                                tint.opacity(isDark ? 0.85 : 0.92),
                                tint.opacity(isDark ? 0.68 : 0.78)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                } else {
                    shape.fill(Color.flyMeSubtleFill)
                }
            }
            .overlay {
                shape.strokeBorder(
                    selected ? tint.opacity(0.45) : Color.flyMeHairline,
                    lineWidth: selected ? 0.9 : 0.7
                )
            }
            .contentShape(shape)
        }
        .buttonStyle(FlyMeCardButtonStyle())
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: selected)
        .accessibilityLabel(title)
        .accessibilityValue(count.map { "\($0) 次" } ?? "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct ModuleIconBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let symbol: String
    let tint: Color
    var size: CGFloat = 34
    var cornerRadius: CGFloat = 11

    var body: some View {
        let isDark = colorScheme == .dark
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(
                LinearGradient(
                    colors: [tint.opacity(isDark ? 0.24 : 0.15), tint.opacity(isDark ? 0.11 : 0.06)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(tint.opacity(isDark ? 0.28 : 0.20), lineWidth: 0.65)
            }
            .accessibilityHidden(true)
    }
}

struct ModuleHeader<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    let symbol: String
    var tint: Color = .flyMeAccent
    @ViewBuilder let trailing: Trailing

    init(
        _ title: String,
        subtitle: String? = nil,
        symbol: String,
        tint: Color = .flyMeAccent,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.tint = tint
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            ModuleIconBadge(symbol: symbol, tint: tint, size: 30, cornerRadius: 9)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            trailing
        }
    }
}

struct BentoTile: View {
    let value: String
    let label: String
    let symbol: String
    let tint: Color
    var progress: Double? = nil
    var compact = false

    var body: some View {
        GlassCard(tint: tint, padding: compact ? 13 : 15, cornerRadius: FlyMeRadius.lg) {
            VStack(alignment: .leading, spacing: compact ? 8 : 10) {
                ModuleIconBadge(symbol: symbol, tint: tint, size: compact ? 28 : 32, cornerRadius: compact ? 9 : 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text(value)
                        .font((compact ? Font.title3 : Font.title2).weight(.bold).monospacedDigit())
                        .fontDesign(.rounded)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .contentTransition(.numericText())
                    Text(label)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let progress {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.flyMeSubtleFill)
                            Capsule()
                                .fill(tint.opacity(0.85))
                                .frame(width: max(6, geo.size.width * min(1, max(0, progress))))
                        }
                    }
                    .frame(height: 4)
                    .padding(.top, 2)
                    .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .accessibilityElement(children: .combine)
    }
}

struct StatusPill: View {
    @Environment(\.colorScheme) private var colorScheme
    let text: String
    var symbol: String? = nil
    var tint: Color = .flyMeAccent

    var body: some View {
        let isDark = colorScheme == .dark
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.caption2.weight(.bold))
            }
            Text(text)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(tint.opacity(isDark ? 0.16 : 0.12), in: .capsule)
        .overlay {
            Capsule().strokeBorder(tint.opacity(isDark ? 0.26 : 0.20), lineWidth: 0.6)
        }
    }
}

struct ScoreRingGauge: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let score: Int
    let tint: Color
    var size: CGFloat = 104
    var lineWidth: CGFloat = 9.5

    var body: some View {
        let progress = max(0.02, min(1, Double(score) / 100.0))
        let isDark = colorScheme == .dark
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [tint.opacity(isDark ? 0.20 : 0.12), .clear],
                        center: .center,
                        startRadius: 4,
                        endRadius: size * 0.56
                    )
                )

            Circle()
                .inset(by: lineWidth / 2)
                .stroke(Color.flyMeSubtleFill, lineWidth: lineWidth)

            Circle()
                .inset(by: lineWidth / 2)
                .stroke(Color.flyMeHairline.opacity(0.6), lineWidth: 0.6)

            Circle()
                .inset(by: lineWidth / 2)
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [tint.opacity(0.45), tint, tint.opacity(0.98)]),
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(max(18, 360 * progress))
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: tint.opacity(isDark ? 0.45 : 0.22), radius: 7)
                .animation(reduceMotion ? nil : .spring(duration: 0.65, bounce: 0.14), value: score)

            VStack(spacing: 0) {
                Text(score.formatted())
                    .font(.system(size: size * 0.35, weight: .bold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText())
                Text("/ 100")
                    .font(.system(size: max(10, size * 0.11), weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
    }
}

struct PageHeader<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder let trailing: Trailing

    init(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 6)
            trailing
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 12)
        .padding(.bottom, 2)
    }
}

struct HeaderIconButton: View {
    let symbol: String
    let label: String
    var tint: Color? = nil
    var size: ControlSize = .regular
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .frame(width: 20, height: 20)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(size)
        .tint(tint)
        .accessibilityLabel(label)
    }
}

struct HeaderCapsuleButton: View {
    let title: String
    let symbol: String
    var tint: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .controlSize(.regular)
        .tint(tint)
    }
}

struct PageActions<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ViewBuilder let content: Content

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        layout { content }
    }
}

struct PageAction: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let symbol: String
    var prominent = false
    var accent = Color.flyMeAccent
    let action: () -> Void

    var body: some View {
        let effectiveTint = prominent && colorScheme == .dark ? darkProminentTint(for: accent) : accent
        Group {
            if prominent {
                Button(action: action) {
                    buttonLabel
                }
                .buttonStyle(.glassProminent)
                .tint(effectiveTint)
            } else {
                Button(action: action) {
                    buttonLabel
                }
                .buttonStyle(.glass)
                .tint(accent)
            }
        }
        .buttonBorderShape(.roundedRectangle(radius: 18))
        .controlSize(.large)
    }

    private func darkProminentTint(for color: Color) -> Color {
        if color == .flyMeAccent {
            return Color(red: 0.32, green: 0.46, blue: 0.95)
        }
        if color == .flyMeMint {
            return Color(red: 0.10, green: 0.64, blue: 0.54)
        }
        return color
    }

    private var buttonLabel: some View {
        Label(title, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 24)
    }
}

// MARK: - Overlays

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
            AuroraBackground(accent: kind.tint)

            Circle()
                .fill(kind.tint.opacity(0.28))
                .frame(width: 420, height: 420)
                .blur(radius: 80)
                .scaleEffect(revealed ? 1.15 : 0.25)
                .opacity(revealed ? 1 : 0)

            Circle()
                .fill(.purple.opacity(0.16))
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
                        .fill(kind.tint.opacity(0.22))
                        .frame(width: 132, height: 132)
                        .glassEffect(.regular.tint(kind.tint.opacity(0.28)), in: .circle)
                        .shadow(color: kind.tint.opacity(0.42), radius: 36)

                    Image(systemName: isDiscreetSensitive ? "checkmark.shield.fill" : kind.symbol)
                        .font(.system(size: 48, weight: .semibold))
                        .symbolEffect(.bounce, value: revealed)
                        .symbolEffectsRemoved(reduceMotion)
                        .foregroundStyle(.white)
                }
                .scaleEffect(revealed ? 1 : 0.2)
                .rotationEffect(.degrees(revealed ? 0 : -18))

                Text(isDiscreetSensitive ? "已记录" : kind.title)
                    .font(.title.weight(.bold))
                    .fontDesign(.rounded)
                    .multilineTextAlignment(.center)
                    .opacity(revealed ? 1 : 0)

                if !reduceMotion {
                    ProgressView(value: countdown)
                        .tint(kind.tint)
                        .frame(width: 96)
                        .accessibilityHidden(true)
                }

                Spacer()

                Button {
                    onDone()
                } label: {
                    Text("完成")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .tint(kind.tint)
                .padding(.horizontal, 28)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : 24)
                .safeAreaPadding(.bottom, 8)
            }
            .padding(.vertical, 32)
        }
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
            AuroraBackground(accent: alert.band.tint)

            Circle()
                .fill(alert.band.tint.opacity(0.26))
                .frame(width: 440, height: 440)
                .blur(radius: 90)
                .scaleEffect(breathing ? 1.16 : 0.82)
                .opacity(breathing ? 0.85 : 0.48)

            Circle()
                .fill(.purple.opacity(0.18))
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
                        .fill(alert.band.tint.opacity(0.22))
                        .frame(width: 132, height: 132)
                        .glassEffect(.regular.tint(alert.band.tint.opacity(0.26)), in: .circle)
                        .shadow(color: alert.band.tint.opacity(0.4), radius: 38)

                    Image(systemName: alert.band.symbol)
                        .font(.system(size: 48, weight: .semibold))
                        .foregroundStyle(.white)
                        .symbolEffect(.breathe, options: .repeating, isActive: !reduceMotion)
                }
                .scaleEffect(revealed ? 1 : 0.35)
                .opacity(revealed ? 1 : 0)

                Text("节奏波动")
                    .font(.title.weight(.bold))
                    .fontDesign(.rounded)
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
                        .padding(.vertical, 12)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .tint(alert.band.tint)
                .padding(.horizontal, 28)
                .opacity(revealed ? 1 : 0)
                .offset(y: revealed ? 0 : 20)
            }
            .padding(.vertical, 32)
        }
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
                .font(.title2.weight(.bold).monospacedDigit())
                .fontDesign(.rounded)
                .foregroundStyle(color)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(width: 126)
        .padding(.vertical, 13)
        .glassEffect(.regular.tint(color.opacity(0.12)), in: .rect(cornerRadius: 20))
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
