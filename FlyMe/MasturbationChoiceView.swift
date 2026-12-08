import SwiftUI

struct MasturbationChoiceView: View {
    @AppStorage("discreetMode") private var discreetMode = true
    @AccessibilityFocusState private var headingFocused: Bool
    @ScaledMetric(relativeTo: .headline) private var buttonWidth = 128.0
    @ScaledMetric(relativeTo: .headline) private var buttonHeight = 98.0
    @State private var contentHeight: CGFloat?
    let onCancel: () -> Void
    let onSelect: (MasturbationSubtype) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                header
                choices
            }
            .padding(20)
            .frame(maxWidth: 440)
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded(.up) } action: { height in
                if height > 0 { contentHeight = height }
            }
        }
        .scrollIndicators(.hidden)
        .presentationDetents([.height(contentHeight ?? 225)])
        .accessibilityAction(.escape, onCancel)
        .onAppear { headingFocused = true }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(CheckInKind.masturbation.displayTitle(discreetMode: discreetMode, coded: true))
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headingFocused)
            Spacer(minLength: 6)
            Button("返回记录列表", systemImage: "xmark", action: onCancel)
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
        }
    }

    private var choices: some View {
        GlassEffectContainer(spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 24) {
                    choice(.solo)
                    choice(.assisted)
                }
                VStack(spacing: 22) {
                    choice(.solo)
                    choice(.assisted)
                }
            }
            .padding(.vertical, 18)
        }
    }

    private func choice(_ subtype: MasturbationSubtype) -> some View {
        let assisted = subtype == .assisted
        let title = assisted ? "他人协助" : "自己"
        let tint = assisted ? Color(red: 0.34, green: 0.81, blue: 0.79) : Color(red: 0.64, green: 0.48, blue: 1)
        let shape = RoundedRectangle(cornerRadius: 22)

        return Button {
            onSelect(subtype)
        } label: {
            VStack(spacing: 8) {
                Image(systemName: assisted ? "person.2.fill" : "person.fill")
                    .font(.title2.weight(.semibold))
                    .frame(height: 30)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            .frame(width: buttonWidth, height: buttonHeight)
            .foregroundStyle(.primary)
            .glassEffect(.clear.interactive(), in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .background {
            shape
                .strokeBorder(tint.opacity(0.54), lineWidth: 3)
                .blur(radius: 10)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .accessibilityHint("保存这条记录")
    }
}
