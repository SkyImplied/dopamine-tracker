import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: AssistantViewModel
    @ObservedObject var applicationMode: ApplicationModeController

    var body: some View {
        ZStack {
            WorkspaceBackground()

            VStack(spacing: 0) {
                AppHeaderView(viewModel: viewModel, applicationMode: applicationMode)

                HStack(alignment: .top, spacing: 18) {
                    WorkflowPanelView(viewModel: viewModel)
                        .frame(minWidth: 440, idealWidth: 472, maxWidth: 500)

                    ActivityPanelView(viewModel: viewModel)
                        .frame(minWidth: 550, maxWidth: .infinity)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }
            .background(
                Color(nsColor: .windowBackgroundColor).opacity(0.73),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.white.opacity(0.56), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.035), radius: 28, y: 12)
            .padding(10)
        }
        .ignoresSafeArea(.container, edges: .top)
        .onAppear { viewModel.start() }
        .dropDestination(for: URL.self) { urls, _ in acceptDrop(urls.first) }
    }

    private func acceptDrop(_ url: URL?) -> Bool {
        guard let url, !viewModel.phase.isWorking else { return false }
        if url.pathExtension.lowercased() == "ipa" {
            viewModel.inputKind = .ipa
            viewModel.acceptInput(url)
            return true
        }

        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
              isDirectory.boolValue else { return false }
        viewModel.inputKind = .source
        viewModel.acceptInput(url)
        return true
    }
}

private struct WorkspaceBackground: View {
    var body: some View {
        Rectangle()
            .fill(Color(nsColor: .windowBackgroundColor))
            .overlay(alignment: .topLeading) {
                RadialGradient(
                    colors: [Color.blue.opacity(0.085), .clear],
                    center: .topLeading,
                    startRadius: 20,
                    endRadius: 590
                )
            }
            .overlay(alignment: .bottomTrailing) {
                RadialGradient(
                    colors: [Color.cyan.opacity(0.055), .clear],
                    center: .bottomTrailing,
                    startRadius: 30,
                    endRadius: 560
                )
            }
            .ignoresSafeArea()
    }
}
