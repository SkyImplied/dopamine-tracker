enum MasturbationSubtype: String, Codable, CaseIterable, Identifiable, Sendable {
    case solo
    case assisted

    var id: Self { self }
    var title: String { self == .solo ? "自己" : "他人" }
}
