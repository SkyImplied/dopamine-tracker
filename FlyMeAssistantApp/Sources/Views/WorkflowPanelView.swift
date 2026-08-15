import SwiftUI

struct WorkflowPanelView: View {
    @ObservedObject var viewModel: AssistantViewModel

    var body: some View {
        VStack(spacing: 11) {
            ScrollView {
                VStack(spacing: 9) {
                    InputWorkflowCard(viewModel: viewModel)
                    CompositionWorkflowCard(viewModel: viewModel)
                    DeviceWorkflowCard(viewModel: viewModel)
                    AutomationWorkflowCard(viewModel: viewModel)
                }
                .padding(.vertical, 1)
            }
            .scrollIndicators(.hidden)

            InstallActionView(viewModel: viewModel)
        }
    }
}

private struct InputWorkflowCard: View {
    @ObservedObject var viewModel: AssistantViewModel

    var body: some View {
        WorkflowCard(
            number: "1",
            title: "项目与路径",
            subtitle: "选择 Xcode 项目文件或构建项目",
            systemImage: "folder.fill.badge.gearshape",
            tone: .blue
        ) {
            VStack(spacing: 8) {
                Button { viewModel.chooseInput() } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "folder.fill")
                            .foregroundStyle(.tint)
                        Text(viewModel.inputURL?.path ?? "选择 IPA 文件或源代码文件夹")
                            .font(.system(size: 12.5, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 6)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }
                    .controlRowStyle()
                }
                .buttonStyle(.plain)
                .focusable(false)
                .disabled(viewModel.phase.isWorking)

                HStack(spacing: 8) {
                    Menu {
                        ForEach(AssistantInputKind.allCases) { kind in
                            Button {
                                viewModel.inputKind = kind
                            } label: {
                                if viewModel.inputKind == kind {
                                    Label(kind.title, systemImage: "checkmark")
                                } else {
                                    Text(kind.title)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: viewModel.inputKind == .source ? "doc.badge.gearshape" : "shippingbox.fill")
                                .foregroundStyle(.tint)
                            Text(inputTypeLabel)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 11)
                        .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .menuStyle(.borderlessButton)
                    .focusable(false)
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.primary.opacity(0.085), lineWidth: 1)
                    }
                    .fixedSize(horizontal: false, vertical: true)

                    if viewModel.inputKind == .source,
                       let project = viewModel.sourceProject,
                       !project.schemes.isEmpty {
                        Picker("Scheme", selection: $viewModel.selectedScheme) {
                            ForEach(project.schemes, id: \.self) { Text($0).tag($0) }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .focusable(false)
                        .frame(width: 145, height: 34)
                    }
                }
            }
        }
    }

    private var inputTypeLabel: String {
        switch viewModel.inputKind {
        case .ipa:
            return "IPA 文件（.ipa）"
        case .source:
            guard let project = viewModel.sourceProject else { return "Xcode 项目 / 源代码" }
            return project.kind == .workspace ? "工作区（.xcworkspace）" : "项目文件（.xcodeproj）"
        }
    }
}

private struct CompositionWorkflowCard: View {
    @ObservedObject var viewModel: AssistantViewModel

    var body: some View {
        WorkflowCard(
            number: "2",
            title: "安装内容",
            subtitle: "选择要安装到设备的内容",
            systemImage: "iphone.gen3.radiowaves.left.and.right",
            tone: .purple
        ) {
            HStack(spacing: 9) {
                ForEach(InstallComposition.allCases) { composition in
                    CompositionChoice(
                        composition: composition,
                        isSelected: viewModel.composition == composition
                    ) {
                        viewModel.composition = composition
                    }
                    .disabled(viewModel.phase.isWorking)
                }
            }
        }
    }
}

private struct CompositionChoice: View {
    let composition: InstallComposition
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: composition.systemImage)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .frame(width: 25)

                VStack(alignment: .leading, spacing: 2) {
                    Text(composition.title)
                        .font(.system(size: 13, weight: .semibold))
                    Text(composition == .phoneOnly ? "不含 Watch" : "包含 Watch")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 2)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.55))
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
                isSelected ? Color.accentColor.opacity(0.075) : Color.primary.opacity(0.018),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? Color.accentColor.opacity(0.60) : Color.primary.opacity(0.09), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .focusable(false)
    }
}

private struct DeviceWorkflowCard: View {
    @ObservedObject var viewModel: AssistantViewModel

    var body: some View {
        WorkflowCard(
            number: "3",
            title: "设备与签名",
            subtitle: "选择设备并配置签名身份",
            systemImage: "checkmark.shield.fill",
            tone: .green
        ) {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    FieldLabel(title: "设备", systemImage: "iphone")
                    if viewModel.devices.isEmpty {
                        Text("没有检测到在线 iPhone")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Picker("设备", selection: $viewModel.selectedDeviceID) {
                            ForEach(viewModel.devices) { device in
                                Text("\(device.name) · iOS \(device.osVersion)").tag(Optional(device.id))
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .focusable(false)
                        .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    Button { viewModel.refreshEnvironment() } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .medium))
                            .frame(width: 34, height: 30)
                            .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 9))
                            .overlay { RoundedRectangle(cornerRadius: 9).stroke(Color.primary.opacity(0.08)) }
                    }
                    .buttonStyle(.plain)
                    .focusable(false)
                    .help("刷新设备与证书")
                    .disabled(viewModel.phase.isWorking)
                }

                HStack(spacing: 8) {
                    FieldLabel(title: "签名账号", systemImage: "person.fill")
                    if viewModel.signingIdentities.isEmpty {
                        Text("没有 Apple Development 证书")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Picker("签名账号", selection: $viewModel.selectedIdentityHash) {
                            ForEach(viewModel.signingIdentities, id: \.hash) { identity in
                                Text(identity.accountName).tag(Optional(identity.hash))
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .focusable(false)
                        .frame(maxWidth: .infinity, minHeight: 34)
                    }
                }

                Text("签名来自当前 Mac 的 Xcode 与钥匙串，不保存 Apple ID 密码。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

private struct FieldLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 15)
            Text(title)
                .lineLimit(1)
        }
        .font(.system(size: 11.5, weight: .medium))
        .frame(width: 78, alignment: .leading)
    }
}

private struct AutomationWorkflowCard: View {
    @ObservedObject var viewModel: AssistantViewModel
    private let presetHours = [1, 6, 12, 24, 48, 72, 120, 168]

    var body: some View {
        WorkflowCard(
            number: "4",
            title: "自动刷新",
            subtitle: "设置自动执行签名并安装的间隔",
            systemImage: "clock.fill",
            tone: .orange
        ) {
            VStack(spacing: 9) {
                HStack {
                    Text("自动刷新")
                        .font(.system(size: 12.5, weight: .semibold))
                    Spacer()
                    Toggle("", isOn: $viewModel.automaticInstallEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                if viewModel.automaticInstallEnabled {
                    HStack(spacing: 9) {
                        Text("刷新间隔")
                            .font(.system(size: 11.5, weight: .medium))
                        Picker("刷新间隔", selection: $viewModel.automaticIntervalHours) {
                            ForEach(intervalOptions, id: \.self) { hours in
                                Text(intervalLabel(hours)).tag(hours)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .focusable(false)
                        .frame(width: 125)

                        Spacer(minLength: 4)
                        HStack(spacing: 5) {
                            Circle()
                                .fill(viewModel.phase.isFailure ? Color.red : Color.green)
                                .frame(width: 7, height: 7)
                            Text(viewModel.automationStatus)
                                .lineLimit(1)
                        }
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(viewModel.phase.isFailure ? Color.red : Color.green)
                    }
                }
            }
        }
    }

    private var intervalOptions: [Int] {
        Array(Set(presetHours + [viewModel.automaticIntervalHours])).sorted()
    }

    private func intervalLabel(_ hours: Int) -> String {
        hours % 24 == 0 ? "每 \(hours / 24) 天" : "每 \(hours) 小时"
    }
}

private struct InstallActionView: View {
    @ObservedObject var viewModel: AssistantViewModel

    var body: some View {
        Button { viewModel.startInstallation() } label: {
            HStack(spacing: 10) {
                Spacer()
                if viewModel.phase.isWorking {
                    ProgressView().controlSize(.small).tint(.white)
                } else {
                    Image(systemName: "bolt.fill")
                }
                Text(viewModel.phase.isWorking ? viewModel.phase.title : "签名并安装")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
                Text("⌘ ↩")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .opacity(0.82)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(viewModel.canInstall ? Color.blue.gradient : Color.gray.gradient)
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(.white.opacity(viewModel.canInstall ? 0.20 : 0.08))
                            .frame(height: 1)
                            .padding(.horizontal, 25)
                            .padding(.top, 4)
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(.white.opacity(0.42), lineWidth: 1)
            }
            .shadow(color: Color.blue.opacity(viewModel.canInstall ? 0.24 : 0), radius: 13, y: 5)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .keyboardShortcut(.return, modifiers: .command)
        .disabled(!viewModel.canInstall)
        .padding(4)
        .background(Color.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 19, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 19, style: .continuous)
                .stroke(Color.blue.opacity(0.16), lineWidth: 1)
        }
    }
}

private enum WorkflowTone {
    case blue, purple, green, orange

    var color: Color {
        switch self {
        case .blue: .blue
        case .purple: .purple
        case .green: .green
        case .orange: .orange
        }
    }
}

private struct WorkflowCard<Content: View>: View {
    let number: String
    let title: String
    let subtitle: String
    let systemImage: String
    let tone: WorkflowTone
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tone.color.opacity(0.14), tone.color.opacity(0.055)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(.white.opacity(0.78), lineWidth: 1)
                    }
                    .shadow(color: tone.color.opacity(0.14), radius: 12, y: 6)

                Image(systemName: systemImage)
                    .font(.system(size: 28, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(tone.color)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                Text(number)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 21, height: 21)
                    .background(tone.color.gradient, in: Circle())
                    .overlay { Circle().stroke(.white.opacity(0.85), lineWidth: 1) }
                    .shadow(color: tone.color.opacity(0.28), radius: 5, y: 2)
                    .offset(x: 7, y: -7)
            }
            .frame(width: 60, height: 60)
            .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 5)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(
            LinearGradient(
                colors: [.white.opacity(0.42), tone.color.opacity(0.024)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.primary.opacity(0.075), lineWidth: 1)
        }
        .shadow(color: tone.color.opacity(0.06), radius: 15, y: 7)
    }
}

private extension View {
    func controlRowStyle() -> some View {
        self
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(Color.primary.opacity(0.022), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.primary.opacity(0.085), lineWidth: 1)
            }
    }
}
