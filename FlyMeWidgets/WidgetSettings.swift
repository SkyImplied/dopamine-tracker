import AppIntents

enum WidgetMetric: String, AppEnum {
    case none, urge, redirected, masturbation, intimacy, explicitContent, nocturnalEmission

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "记录指标"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .none: "不显示",
        .urge: "欲望来袭",
        .redirected: "成功转移",
        .masturbation: "自慰",
        .intimacy: "房事",
        .explicitContent: "看黄",
        .nocturnalEmission: "遗精"
    ]

    var kind: CheckInKind? { CheckInKind(rawValue: rawValue) }
}

extension WidgetPeriod: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "统计周期"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .week: "本周",
        .month: "本月"
    ]
}

enum WidgetVisibility: String, AppEnum {
    case followApp, discreet, full

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "显示方式"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .followApp: "跟随 App",
        .discreet: "低调显示",
        .full: "显示完整名称"
    ]

    func isDiscreet(appSetting: Bool) -> Bool {
        switch self {
        case .followApp: appSetting
        case .discreet: true
        case .full: false
        }
    }
}

struct WidgetSettings: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "自律概览"
    static let description = IntentDescription("选择要显示的记录指标、统计周期和名称显示方式。")

    @Parameter(title: "指标一", default: .redirected)
    var firstMetric: WidgetMetric

    @Parameter(title: "指标二", default: WidgetMetric.none)
    var secondMetric: WidgetMetric

    @Parameter(title: "指标三", default: WidgetMetric.none)
    var thirdMetric: WidgetMetric

    @Parameter(title: "统计周期", default: .week)
    var period: WidgetPeriod

    @Parameter(title: "显示方式", default: .followApp)
    var visibility: WidgetVisibility

    static var parameterSummary: some ParameterSummary {
        Switch(.widgetFamily) {
            Case(.systemSmall) {
                Summary {
                    \.$firstMetric
                    \.$period
                    \.$visibility
                }
            }
            Case(.systemMedium) {
                Summary {
                    \.$firstMetric
                    \.$secondMetric
                    \.$period
                    \.$visibility
                }
            }
            DefaultCase {
                Summary {
                    \.$firstMetric
                    \.$secondMetric
                    \.$thirdMetric
                    \.$period
                    \.$visibility
                }
            }
        }
    }

    func kinds(limit: Int) -> [CheckInKind] {
        var seen: Set<CheckInKind> = []
        return [firstMetric, secondMetric, thirdMetric].prefix(limit)
            .compactMap(\.kind)
            .filter { seen.insert($0).inserted }
    }
}
