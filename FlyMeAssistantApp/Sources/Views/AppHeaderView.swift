import AppKit
import SwiftUI

struct AppHeaderView: View {
    @ObservedObject var viewModel: AssistantViewModel
    @ObservedObject var applicationMode: ApplicationModeController
    @State private var isHoveringBackgroundButton = false

    var body: some View {
        HStack(spacing: 16) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .scaledToFit()
                .frame(width: 54, height: 54)
                .shadow(color: Color.accentColor.opacity(0.20), radius: 11, y: 5)

            VStack(alignment: .leading, spacing: 4) {
                Text("iPhone编译助手")
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                Text("签名、构建与设备安装")
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                applicationMode.isSilentMode = true
            } label: {
                Label("后台运行", systemImage: "moon.zzz.fill")
                    .font(.system(size: 13.5, weight: .semibold))
                    .padding(.horizontal, 15)
                    .padding(.vertical, 10)
                    .background(
                        isHoveringBackgroundButton ? Color.primary.opacity(0.085) : Color.primary.opacity(0.04),
                        in: Capsule()
                    )
                    .overlay { Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 1) }
            }
            .buttonStyle(.plain)
            .focusable(false)
            .onHover { isHoveringBackgroundButton = $0 }
            .help("隐藏主窗口和 Dock 图标，继续在菜单栏运行")

            phaseBadge
        }
        .padding(.leading, 24)
        .padding(.trailing, 24)
        .padding(.top, 48)
        .padding(.bottom, 17)
    }

    private var phaseBadge: some View {
        HStack(spacing: 7) {
            if viewModel.phase.isWorking {
                ProgressView().controlSize(.mini)
            } else {
                Circle().fill(statusColor).frame(width: 7, height: 7)
            }
            Text(viewModel.phase.title)
                .font(.system(size: 13, weight: .semibold))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.primary.opacity(0.035), in: Capsule())
        .overlay { Capsule().stroke(Color.primary.opacity(0.055), lineWidth: 1) }
    }

    private var statusColor: Color {
        if viewModel.phase.isSuccess { return .green }
        if viewModel.phase.isFailure { return .red }
        return .secondary
    }
}
