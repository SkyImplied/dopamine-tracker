import SwiftUI

struct MasturbationChoiceView: View {
    @AppStorage("discreetMode") private var discreetMode = true
    @AccessibilityFocusState private var headingFocused: Bool
    @ScaledMetric(relativeTo: .headline) private var buttonHeight = 96.0
    @State private var contentHeight: CGFloat?
    let onCancel: () -> Void
    let onSelect: (MasturbationSubtype) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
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
        .presentationDetents([.height(contentHeight ?? 215)])
        .accessibilityAction(.escape, onCancel)
        .onAppear { headingFocused = true }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(CheckInKind.masturbation.displayTitle(discreetMode: discreetMode, coded: true))
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headingFocused)
            Spacer(minLength: 6)
            Button("返回记录列表", systemImage: "xmark", action: onCancel)
                .labelStyle(.iconOnly)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.regular)
        }
    }

    private var choices: some View {
        GlassEffectContainer(spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) {
                    choice(.solo)
                    choice(.assisted)
                }
                VStack(spacing: 14) {
                    choice(.solo)
                    choice(.assisted)
                }
            }
            .padding(.bottom, 6)
        }
    }

    private func choice(_ subtype: MasturbationSubtype) -> some View {
        let assisted = subtype == .assisted
        let title = assisted ? "他人协助" : "自己"
        let tint = assisted ? Color.flyMeMint : Color.purple

        return Button {
            onSelect(subtype)
        } label: {
            VStack(spacing: 8) {
                Image(systemName: assisted ? "person.2.fill" : "person.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(height: 28)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .frame(height: buttonHeight)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: 22))
        .tint(tint)
        .accessibilityHint("保存这条记录")
    }
}
