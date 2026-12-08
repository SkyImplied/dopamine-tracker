import Foundation
import SwiftUI

enum CheckInKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case urge
    case redirected
    case masturbation
    case intimacy
    case explicitContent
    case nocturnalEmission

    var id: Self { self }

    var isSensitive: Bool {
        switch self {
        case .masturbation, .intimacy, .explicitContent, .nocturnalEmission: true
        case .urge, .redirected: false
        }
    }

    var title: String {
        switch self {
        case .urge: "欲望来袭"
        case .redirected: "成功转移"
        case .masturbation: "自慰"
        case .intimacy: "房事"
        case .explicitContent: "看黄"
        case .nocturnalEmission: "遗精"
        }
    }

    var symbol: String {
        switch self {
        case .urge: "waveform.path.ecg"
        case .redirected: "wind"
        case .masturbation: "hand.raised.fill"
        case .intimacy: "heart.fill"
        case .explicitContent: "eye.slash.fill"
        case .nocturnalEmission: "moon.stars.fill"
        }
    }

    var tint: Color {
        switch self {
        case .urge: .orange
        case .redirected: .mint
        case .masturbation: .purple
        case .intimacy: .pink
        case .explicitContent: .indigo
        case .nocturnalEmission: .cyan
        }
    }

    func displayTitle(discreetMode: Bool, coded: Bool = false) -> String {
        guard discreetMode && isSensitive else { return title }
        guard coded else { return "私密记录" }
        return switch self {
        case .masturbation: "私密 A"
        case .intimacy: "私密 B"
        case .explicitContent: "私密 C"
        case .nocturnalEmission: "私密 D"
        case .urge, .redirected: title
        }
    }

    func displaySymbol(discreetMode: Bool) -> String {
        discreetMode && isSensitive ? "lock.fill" : symbol
    }

    func displayTint(discreetMode: Bool) -> Color {
        discreetMode && isSensitive ? .purple : tint
    }

}

enum ScoreBand: String, CaseIterable, Identifiable {
    case steady
    case growing
    case adjusting
    case caring

    var id: Self { self }

    static func band(for score: Int) -> Self {
        switch score {
        case 85...: .steady
        case 70..<85: .growing
        case 55..<70: .adjusting
        default: .caring
        }
    }

    var rangeLabel: String {
        switch self {
        case .steady: "85–100"
        case .growing: "70–84"
        case .adjusting: "55–69"
        case .caring: "0–54"
        }
    }

    var title: String {
        switch self {
        case .steady: "稳定前行"
        case .growing: "节奏良好"
        case .adjusting: "正在调整"
        case .caring: "需要关怀"
        }
    }

    var symbol: String {
        switch self {
        case .steady: "sparkles"
        case .growing: "leaf.fill"
        case .adjusting: "arrow.trianglehead.2.clockwise"
        case .caring: "heart.fill"
        }
    }

    var tint: Color {
        switch self {
        case .steady: .mint
        case .growing: .cyan
        case .adjusting: .orange
        case .caring: .pink
        }
    }

}
