import XCTest
@testable import FlyMeAssistant

final class InstallationIntegrationTests: XCTestCase {
    private var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func environment() throws -> (DeviceInfo, SigningIdentity) {
        guard ProcessInfo.processInfo.environment["FLYME_RUN_DEVICE_TESTS"] == "1" else {
            throw XCTSkip("设置 FLYME_RUN_DEVICE_TESTS=1 才运行真机安装测试")
        }
        guard let device = try EnvironmentService.pairedIPhones().first else {
            throw XCTSkip("没有在线且已配对的 iPhone")
        }
        return (device, try EnvironmentService.signingIdentity())
    }

    func testSourcePhoneOnlyBuildAndInstall() throws {
        let (device, identity) = try environment()
        let project = try SourceProjectService.resolve(in: repositoryRoot)
        let scheme = project.schemes.first(where: { $0 == "FlyMe" }) ?? project.schemes[0]
        let request = InstallationRequest(
            inputKind: .source,
            inputURL: repositoryRoot,
            composition: .phoneOnly,
            device: device,
            identity: identity,
            sourceProject: project,
            scheme: scheme
        )

        let message = try InstallationService.perform(
            request: request,
            phase: { _ in },
            log: { text in FileHandle.standardOutput.write(Data(text.utf8)) }
        )
        XCTAssertTrue(message.contains(device.name))
    }

    func testIPAWithWatchResignAndInstall() throws {
        let (device, identity) = try environment()
        let ipaURL = repositoryRoot.appendingPathComponent("release/FlyMe-AltStore-unsigned.ipa")
        XCTAssertTrue(FileManager.default.fileExists(atPath: ipaURL.path))
        let request = InstallationRequest(
            inputKind: .ipa,
            inputURL: ipaURL,
            composition: .phoneAndWatch,
            device: device,
            identity: identity,
            sourceProject: nil,
            scheme: nil
        )

        let message = try InstallationService.perform(
            request: request,
            phase: { _ in },
            log: { text in FileHandle.standardOutput.write(Data(text.utf8)) }
        )
        XCTAssertTrue(message.contains("签名后的 IPA"))
    }

    func testIPAPhoneOnlyResignAndInstall() throws {
        let (device, identity) = try environment()
        let ipaURL = repositoryRoot.appendingPathComponent("release/FlyMe-AltStore-unsigned.ipa")
        let request = InstallationRequest(
            inputKind: .ipa,
            inputURL: ipaURL,
            composition: .phoneOnly,
            device: device,
            identity: identity,
            sourceProject: nil,
            scheme: nil
        )

        let message = try InstallationService.perform(
            request: request,
            phase: { _ in },
            log: { text in FileHandle.standardOutput.write(Data(text.utf8)) }
        )
        XCTAssertTrue(message.contains("签名后的 IPA"))
    }

    func testIPhoneSourceBuildAndInstallWithLegacyWatchPreference() throws {
        let (device, identity) = try environment()
        let project = try SourceProjectService.resolve(in: repositoryRoot)
        let scheme = project.schemes.first(where: { $0 == "FlyMe" }) ?? project.schemes[0]
        let request = InstallationRequest(
            inputKind: .source,
            inputURL: repositoryRoot,
            composition: .phoneAndWatch,
            device: device,
            identity: identity,
            sourceProject: project,
            scheme: scheme
        )

        let message = try InstallationService.perform(
            request: request,
            phase: { _ in },
            log: { text in FileHandle.standardOutput.write(Data(text.utf8)) }
        )
        XCTAssertTrue(message.contains(device.name))
    }
}
