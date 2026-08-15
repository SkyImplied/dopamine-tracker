import SwiftUI

struct ActivityPanelView: View {
    @ObservedObject var viewModel: AssistantViewModel

    var body: some View {
        VStack(spacing: 14) {
            statusSurface
            logSurface
        }
    }

    private var statusSurface: some View {
        HStack(spacing: 11) {
            StatusMetricCard(
                title: "在线设备",
                value: viewModel.devices.isEmpty ? "未连接" : "\(viewModel.devices.count) 台",
                detail: viewModel.devices.isEmpty ? "等待连接" : "已连接",
                systemImage: "iphone.radiowaves.left.and.right",
                tint: viewModel.devices.isEmpty ? .orange : .green
            )
            StatusMetricCard(
                title: "签名团队",
                value: viewModel.signingIdentity?.teamIdentifier ?? "未就绪",
                detail: viewModel.signingIdentity == nil ? "需要配置" : "有效",
                systemImage: "checkmark.shield.fill",
                tint: viewModel.signingIdentity == nil ? .orange : .blue
            )
            StatusMetricCard(
                title: "自动任务",
                value: viewModel.automaticInstallEnabled ? viewModel.automaticIntervalDescription : "未开启",
                detail: viewModel.automaticInstallEnabled ? "已启用" : "已停用",
                systemImage: "clock.badge.checkmark",
                tint: viewModel.automaticInstallEnabled ? .purple : .secondary
            )
        }
        .padding(11)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.primary.opacity(0.07), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.025), radius: 14, y: 6)
    }

    private var logSurface: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("运行记录")
                        .font(.system(size: 17, weight: .bold))
                    Text(viewModel.xcodeVersion)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("清空") { viewModel.clearLog() }
                    .buttonStyle(.plain)
                    .focusable(false)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.035), in: Capsule())
                    .overlay { Capsule().stroke(Color.primary.opacity(0.065), lineWidth: 1) }
            }
            .padding(.horizontal, 17)
            .padding(.top, 16)
            .padding(.bottom, 12)

            ScrollViewReader { proxy in
                ScrollView {
                    Text(viewModel.logText.isEmpty ? "等待操作…" : viewModel.logText)
                        .font(.system(size: 12.25, design: .monospaced))
                        .foregroundStyle(.primary.opacity(0.80))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .padding(13)
                        .id("log-end")
                }
                .background(Color.primary.opacity(0.018))
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(Color.primary.opacity(0.075), lineWidth: 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .padding(.horizontal, 15)
                .onChange(of: viewModel.logText) {
                    withAnimation(.easeOut(duration: 0.12)) {
                        proxy.scrollTo("log-end", anchor: .bottom)
                    }
                }
            }

            if case let .success(message) = viewModel.phase {
                ResultBanner(message: message, tint: .green, systemImage: "checkmark.circle.fill")
            } else if case let .failed(message) = viewModel.phase {
                ResultBanner(message: message, tint: .red, systemImage: "exclamationmark.triangle.fill")
            } else {
                Color.clear.frame(height: 14)
            }
        }
        .frame(maxHeight: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 21, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 21, style: .continuous)
                .stroke(Color.primary.opacity(0.075), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.03), radius: 18, y: 8)
    }
}

private struct StatusMetricCard: View {
    let title: String
    let value: String
    let detail: String
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)
                .frame(width: 47, height: 47)
                .background(tint.opacity(0.105), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(detail)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 76)
        .background(Color.white.opacity(0.23), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(Color.primary.opacity(0.045), lineWidth: 1)
        }
    }
}

private struct ResultBanner: View {
    let message: String
    let tint: Color
    let systemImage: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
            Text(message)
                .font(.system(size: 11.5, weight: .medium))
                .lineLimit(2)
            Spacer(minLength: 5)
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.bold))
                .opacity(0.72)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 13)
        .frame(minHeight: 48)
        .background(tint.opacity(0.085), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 15)
        .padding(.vertical, 14)
    }
}
