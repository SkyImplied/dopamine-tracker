import AVFoundation
import Foundation
import Observation

@MainActor
@Observable
final class CompanionVoiceSettings {
    enum Provider: String, CaseIterable, Identifiable {
        case siliconFlow, grok, custom

        var id: Self { self }
        var title: String {
            switch self {
            case .siliconFlow: "硅基流动"
            case .grok: "Grok"
            case .custom: "自定义接口"
            }
        }
        var keychainAccount: String { "companion-voice-\(rawValue)-api-key" }
    }

    enum Preset: String, CaseIterable, Identifiable {
        case claire, diana, bella

        var id: Self { self }
        var title: String {
            switch self {
            case .claire: "Claire · 温柔"
            case .diana: "Diana · 欢快"
            case .bella: "Bella · 活泼"
            }
        }
    }

    enum GrokVoice: String, CaseIterable, Identifiable {
        case ara, eve, sal, rex, leo

        var id: Self { self }
        var title: String {
            switch self {
            case .ara: "Ara · 温暖"
            case .eve: "Eve · 活泼"
            case .sal: "Sal · 平稳"
            case .rex: "Rex · 清晰"
            case .leo: "Leo · 沉稳"
            }
        }
    }

    static let siliconModel = "FunAudioLLM/CosyVoice2-0.5B"
    private static let siliconURL = URL(string: "https://api.siliconflow.cn/v1/audio/speech")!
    private static let grokURL = URL(string: "https://api.x.ai/v1/tts")!
    private let defaults: UserDefaults
    var enabled: Bool { didSet { defaults.set(enabled, forKey: "companion.voice.enabled") } }
    var provider: Provider { didSet { defaults.set(provider.rawValue, forKey: "companion.voice.provider") } }
    var preset: Preset { didSet { defaults.set(preset.rawValue, forKey: "companion.voice.preset") } }
    var grokVoice: GrokVoice { didSet { defaults.set(grokVoice.rawValue, forKey: "companion.voice.grokVoice") } }
    var customURL: String { didSet { defaults.set(customURL, forKey: "companion.voice.url") } }
    var customModel: String { didSet { defaults.set(customModel, forKey: "companion.voice.model") } }
    var customVoice: String { didSet { defaults.set(customVoice, forKey: "companion.voice.voice") } }
    private(set) var savedKeyProviders: Set<Provider>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = defaults.bool(forKey: "companion.voice.enabled")
        provider = Provider(rawValue: defaults.string(forKey: "companion.voice.provider") ?? "") ?? .siliconFlow
        preset = Preset(rawValue: defaults.string(forKey: "companion.voice.preset") ?? "") ?? .claire
        grokVoice = GrokVoice(rawValue: defaults.string(forKey: "companion.voice.grokVoice") ?? "") ?? .ara
        customURL = defaults.string(forKey: "companion.voice.url") ?? ""
        customModel = defaults.string(forKey: "companion.voice.model") ?? ""
        customVoice = defaults.string(forKey: "companion.voice.voice") ?? ""
        savedKeyProviders = Set(Provider.allCases.filter { KeychainStore.read(account: $0.keychainAccount) != nil })
    }

    var hasSeparateKey: Bool { savedKeyProviders.contains(provider) }

    func saveKey(_ value: String) throws {
        let key = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if key.isEmpty {
            try KeychainStore.delete(account: provider.keychainAccount)
            savedKeyProviders.remove(provider)
        } else {
            try KeychainStore.save(key, account: provider.keychainAccount)
            savedKeyProviders.insert(provider)
        }
    }

    func snapshot() throws -> CompanionSpeechConfiguration {
        let separateKey = KeychainStore.read(account: provider.keychainAccount)
        switch provider {
        case .siliconFlow:
            guard let key = separateKey ?? chatKey(for: .siliconFlow) else {
                throw CompanionSpeechError.missingKey
            }
            return CompanionSpeechConfiguration(
                url: Self.siliconURL, api: .compatible(model: Self.siliconModel),
                voice: "\(Self.siliconModel):\(preset.rawValue)", apiKey: key
            )
        case .grok:
            guard let key = separateKey ?? chatKey(for: .grok) else { throw CompanionSpeechError.missingKey }
            return CompanionSpeechConfiguration(url: Self.grokURL, api: .grok, voice: grokVoice.rawValue, apiKey: key)
        case .custom:
            guard let url = CompanionSpeechConfiguration.endpoint(from: customURL) else {
                throw CompanionSpeechError.invalidURL
            }
            let model = customModel.trimmingCharacters(in: .whitespacesAndNewlines)
            let voice = customVoice.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !model.isEmpty, !voice.isEmpty else { throw CompanionSpeechError.missingModelOrVoice }
            guard let key = separateKey else { throw CompanionSpeechError.missingKey }
            return CompanionSpeechConfiguration(url: url, api: .compatible(model: model), voice: voice, apiKey: key)
        }
    }

    private func chatKey(for provider: AIProvider) -> String? {
        KeychainStore.read(account: AISettings.Scope.companion.keychainAccount(for: provider))
    }
}

struct CompanionSpeechConfiguration: Sendable {
    enum API: Sendable, Equatable {
        case compatible(model: String)
        case grok
    }

    let url: URL
    let api: API
    let voice: String
    let apiKey: String

    static func endpoint(from input: String) -> URL? {
        guard var components = URLComponents(string: input.trimmingCharacters(in: .whitespacesAndNewlines)),
              components.scheme?.lowercased() == "https", let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil else { return nil }
        while components.path.last == "/" { components.path.removeLast() }
        if components.path.isEmpty { components.path = "/v1" }
        if !components.path.hasSuffix("/audio/speech") { components.path += "/audio/speech" }
        return components.url
    }
}

enum CompanionSpeechError: LocalizedError {
    case missingKey, invalidURL, missingModelOrVoice, invalidAudio, unavailable, server(Int)

    var errorDescription: String? {
        switch self {
        case .missingKey: "请在虚拟人物设置里保存语音 API 密钥。"
        case .invalidURL: "请输入 HTTPS 语音接口地址。"
        case .missingModelOrVoice: "请填写语音模型和音色 ID。"
        case .invalidAudio: "语音接口未返回可播放的音频。"
        case .unavailable: "暂时无法播放语音，请稍后重试。"
        case .server(401), .server(403): "语音接口鉴权失败，请检查密钥和权限。"
        case .server(400), .server(404), .server(422): "请检查语音接口、模型和音色。"
        case .server(429): "语音接口请求受限，请稍后重试。"
        case .server(let status): "语音服务暂时不可用（\(status)）。"
        }
    }
}

enum CompanionSpeechClient {
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.timeoutIntervalForResource = 30
        return URLSession(configuration: configuration)
    }()

    static func synthesize(_ text: String, with configuration: CompanionSpeechConfiguration) async throws -> Data {
        var request = URLRequest(url: configuration.url, timeoutInterval: 25)
        request.httpMethod = "POST"
        request.setValue("Bearer \(configuration.apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        switch configuration.api {
        case .compatible(let model):
            request.httpBody = try encoder.encode(SpeechRequest(model: model, input: text, voice: configuration.voice))
        case .grok:
            request.httpBody = try encoder.encode(GrokSpeechRequest(text: text, voice_id: configuration.voice))
        }
        let (audio, response) = try await session.data(for: request, delegate: DirectSpeechRequest())
        guard let http = response as? HTTPURLResponse else { throw CompanionSpeechError.unavailable }
        guard (200..<300).contains(http.statusCode) else { throw CompanionSpeechError.server(http.statusCode) }
        let mime = http.mimeType?.lowercased()
        guard !audio.isEmpty, audio.count <= 4_000_000,
              mime?.hasPrefix("text/") != true, mime?.contains("json") != true else {
            throw CompanionSpeechError.invalidAudio
        }
        return audio
    }

    private struct SpeechRequest: Encodable {
        let model: String
        let input: String
        let voice: String
        let response_format = "mp3"
    }

    private struct GrokSpeechRequest: Encodable {
        struct OutputFormat: Encodable {
            let codec = "mp3"
        }

        let text: String
        let voice_id: String
        let language = "auto"
        let output_format = OutputFormat()
    }

    private final class DirectSpeechRequest: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }
}

@MainActor
@Observable
final class CompanionVoicePlayback: NSObject, AVAudioPlayerDelegate {
    enum Phase: Equatable {
        case idle, loading, playing, failed(String)
    }

    private(set) var phase: Phase = .idle
    private(set) var clipID: UUID?
    private(set) var finishedAt: Date?
    @ObservationIgnored private var request: Task<Void, Never>?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var cachedClip: Clip?
    @ObservationIgnored private var mouthLevel = 0.0

    private struct Clip {
        let id: UUID
        let url: URL
        let api: CompanionSpeechConfiguration.API
        let voice: String
        let audio: Data

        func matches(id: UUID, configuration: CompanionSpeechConfiguration) -> Bool {
            self.id == id && url == configuration.url && api == configuration.api && voice == configuration.voice
        }
    }

    var isBusy: Bool { phase == .loading || phase == .playing }

    func play(_ text: String, id: UUID, using settings: CompanionVoiceSettings) {
        stop()
        clipID = id
        finishedAt = nil
        do {
            let configuration = try settings.snapshot()
            if let cachedClip, cachedClip.matches(id: id, configuration: configuration) {
                try playAudio(cachedClip.audio)
                return
            }
            phase = .loading
            request = Task { [weak self] in
                do {
                    let audio = try await CompanionSpeechClient.synthesize(text, with: configuration)
                    try Task.checkCancellation()
                    guard let self else { return }
                    request = nil
                    try playAudio(audio)
                    cachedClip = Clip(id: id, url: configuration.url, api: configuration.api,
                                      voice: configuration.voice, audio: audio)
                } catch {
                    guard !Task.isCancelled else { return }
                    self?.fail(error)
                }
            }
        } catch {
            fail(error)
        }
    }

    func stop() {
        request?.cancel()
        request = nil
        player?.stop()
        player = nil
        mouthLevel = 0
        if isBusy { finishedAt = .now }
        phase = .idle
    }

    func mouthOpening() -> Double {
        guard let player, player.isPlaying else { return 0 }
        player.updateMeters()
        let power = Double(player.averagePower(forChannel: 0))
        let opening = min(1, max(0, (power + 42) / 24))
        mouthLevel += (opening - mouthLevel) * (opening > mouthLevel ? 0.78 : 0.55)
        return mouthLevel
    }

    private func playAudio(_ audio: Data) throws {
        guard let player = try? AVAudioPlayer(data: audio), player.duration > 0 else {
            throw CompanionSpeechError.invalidAudio
        }
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        if session.category != .ambient { try session.setCategory(.ambient) }
        try session.setActive(true)
        #endif
        player.delegate = self
        player.isMeteringEnabled = true
        guard player.play() else { throw CompanionSpeechError.unavailable }
        self.player = player
        phase = .playing
    }

    private func fail(_ error: Error) {
        request = nil
        player = nil
        finishedAt = .now
        phase = .failed((error as? CompanionSpeechError)?.errorDescription
                        ?? CompanionSpeechError.unavailable.localizedDescription)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let identity = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let current = self.player, ObjectIdentifier(current) == identity else { return }
            if flag {
                stop()
            } else {
                fail(CompanionSpeechError.invalidAudio)
            }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: (any Error)?) {
        audioPlayerDidFinishPlaying(player, successfully: false)
    }
}
