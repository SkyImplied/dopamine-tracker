import MapKit
import SwiftUI
import UIKit

struct DisciplineMapCard: View {
    @Environment(CheckInStore.self) private var store
    @Environment(CheckInLocationStore.self) private var locationStore
    @Environment(\.openURL) private var openURL
    @AppStorage("discreetMode") private var discreetMode = true
    @State private var selectedKinds = Set(CheckInKind.allCases)

    var body: some View {
        let coordinates = locationStore.locations(for: store.activeCloudKey)
        let pins = visiblePins(at: coordinates)
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        title
                        Spacer()
                        filters
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        title
                        filters
                    }
                }

                DisciplineMap(pins: pins, discreetMode: discreetMode)
                    .id(store.activeCloudKey)

                ViewThatFits(in: .horizontal) {
                    HStack {
                        recordCount(pins)
                        Spacer()
                        locationControls
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        recordCount(pins)
                        locationControls
                    }
                }

                if let status = locationStatus(hasLocations: !coordinates.isEmpty, hasPins: !pins.isEmpty) {
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var title: some View {
        Label("自律地图", systemImage: "map")
            .font(.title3.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
    }

    private var filters: some View {
        Menu {
            Button("全部指标", systemImage: "line.3.horizontal") {
                selectedKinds = Set(CheckInKind.allCases)
            }
            Menu("仅显示一个指标", systemImage: "scope") {
                ForEach(CheckInKind.allCases) { kind in
                    Button(kindTitle(kind), systemImage: kind.displaySymbol(discreetMode: discreetMode)) {
                        selectedKinds = [kind]
                    }
                }
            }
            Section("地图指标") {
                ForEach(CheckInKind.allCases) { kind in
                    Button {
                        if selectedKinds.remove(kind) == nil {
                            selectedKinds.insert(kind)
                        }
                    } label: {
                        Label(kindTitle(kind), systemImage: selectedKinds.contains(kind) ? "checkmark" : "circle")
                    }
                    .disabled(selectedKinds.count == 1 && selectedKinds.contains(kind))
                    .menuActionDismissBehavior(.disabled)
                }
            }
        } label: {
            Label(filterTitle, systemImage: "line.3.horizontal.decrease")
                .font(.subheadline.weight(.medium))
        }
        .buttonStyle(.glass)
        .accessibilityLabel("地图指标")
        .accessibilityValue(filterTitle)
    }

    private var filterTitle: String {
        if selectedKinds.count == CheckInKind.allCases.count { return "全部指标" }
        if selectedKinds.count == 1, let kind = selectedKinds.first { return kindTitle(kind) }
        return "\(selectedKinds.count) 项指标"
    }

    private func kindTitle(_ kind: CheckInKind) -> String {
        kind.displayTitle(discreetMode: discreetMode, coded: true)
    }

    private func recordCount(_ pins: [DisciplineMapPin]) -> some View {
        let count = pins.reduce(0) { $0 + $1.records.count }
        return Label("\(count) 条地点记录", systemImage: "mappin")
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var locationControls: some View {
        if !locationStore.isEnabled {
            Button("开启地点记录", systemImage: "location") {
                locationStore.setEnabled(true)
            }
            .font(.subheadline.weight(.medium))
            .buttonStyle(.glass)
        } else {
            Menu {
                if locationStore.authorizationStatus == .notDetermined {
                    Button("允许定位", systemImage: "location") {
                        locationStore.setEnabled(true)
                    }
                }
                if locationStore.authorizationStatus == .denied || locationStore.authorizationStatus == .restricted {
                    Button("打开系统设置", systemImage: "gear") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
                Button("关闭地点记录", systemImage: "location.slash") {
                    locationStore.setEnabled(false)
                }
            } label: {
                Label("定位设置", systemImage: "location")
                    .font(.subheadline.weight(.medium))
            }
            .buttonStyle(.glass)
        }
    }

    private func locationStatus(hasLocations: Bool, hasPins: Bool) -> String? {
        guard locationStore.isEnabled else {
            return "打卡地点仅存本机。"
        }
        switch locationStore.authorizationStatus {
        case .denied, .restricted:
            return "请在系统设置中允许定位。"
        case .notDetermined:
            return "等待定位授权。"
        default:
            if locationStore.lastCaptureFailed { return "未能保存地点，下次打卡重试。" }
            guard !hasPins else { return nil }
            return hasLocations ? "所选指标暂无地点。" : "下次打卡时记录地点。"
        }
    }

    private func visiblePins(at coordinates: [UUID: CheckInCoordinate]) -> [DisciplineMapPin] {
        guard !coordinates.isEmpty else { return [] }
        var pins: [DisciplineMapPin.ID: DisciplineMapPin] = [:]
        var order: [DisciplineMapPin.ID] = []
        for entry in store.entries where selectedKinds.contains(entry.kind) {
            guard let location = coordinates[entry.id], CLLocationCoordinate2DIsValid(location.coordinate) else { continue }
            let id = DisciplineMapPin.ID(location)
            if pins[id] == nil {
                pins[id] = DisciplineMapPin(id: id, location: location, records: [])
                order.append(id)
            }
            pins[id]?.records.append(entry)
        }
        return order.compactMap { pins[$0] }
    }
}

private struct DisciplineMapPin: Identifiable {
    struct ID: Hashable {
        let latitude: Int
        let longitude: Int

        init(_ location: CheckInCoordinate) {
            latitude = Int((location.latitude * 1_000).rounded())
            longitude = Int((location.longitude * 1_000).rounded())
        }
    }

    let id: ID
    let location: CheckInCoordinate
    var records: [CheckIn]

    var kind: CheckInKind? {
        guard let first = records.first?.kind, records.allSatisfy({ $0.kind == first }) else { return nil }
        return first
    }
}

private struct DisciplineMap: View {
    let pins: [DisciplineMapPin]
    let discreetMode: Bool
    @State private var camera: MapCameraPosition = .automatic
    @State private var scale: MapScale? = .overview
    @State private var lastCenter: CLLocationCoordinate2D?
    @State private var selection: DisciplineMapPin.ID?
    @State private var detail: DisciplineMapPin?

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(MapScale.allCases) { preset in
                    Button(preset.rawValue) { setScale(preset) }
                        .font(.subheadline.weight(scale == preset ? .semibold : .regular))
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(scale == preset ? .white.opacity(0.12) : .clear, in: .rect(cornerRadius: 8))
                        .contentShape(.rect)
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(scale == preset ? .isSelected : [])
                }
            }
            .padding(4)
            .background(.quaternary, in: .rect(cornerRadius: 12))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("地图视角")

            Map(position: $camera, interactionModes: [.pan, .zoom], selection: $selection) {
                ForEach(pins) { pin in
                    Marker(
                        pinTitle(pin),
                        systemImage: pin.kind?.displaySymbol(discreetMode: discreetMode) ?? "mappin",
                        coordinate: pin.location.coordinate
                    )
                    .tint(pin.kind?.displayTint(discreetMode: discreetMode) ?? .teal)
                    .tag(pin.id)
                }
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .mapControls { MapScaleView() }
            .onMapCameraChange(frequency: .onEnd) { context in
                lastCenter = context.region.center
                if camera.positionedByUser { scale = nil }
            }
            .frame(height: 260)
            .clipShape(.rect(cornerRadius: 16))
            .overlay {
                if pins.isEmpty {
                    Text("暂无匹配的地点")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: .capsule)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityIdentifier("disciplineMap")
        }
        .onChange(of: pins.map(\.id), initial: true) { _, _ in
            if scale == .overview { setScale(.overview) }
        }
        .onChange(of: selection) { _, id in
            detail = pins.first { $0.id == id }
        }
        .sheet(item: $detail, onDismiss: { selection = nil }) { pin in
            DisciplineMapPinDetails(pin: pin, discreetMode: discreetMode)
                .presentationDetents([.medium, .large])
        }
    }

    private func setScale(_ preset: MapScale) {
        if preset == .overview {
            camera = pins.count == 1
                ? .region(region(center: pins[0].location.coordinate, meters: 6_000))
                : .automatic
            scale = preset
        } else if let meters = preset.meters,
                  let center = (scale == .overview ? pins.first?.location.coordinate : nil)
                    ?? lastCenter ?? pins.first?.location.coordinate {
            camera = .region(region(center: center, meters: meters))
            scale = preset
        }
    }

    private func region(center: CLLocationCoordinate2D, meters: CLLocationDistance) -> MKCoordinateRegion {
        MKCoordinateRegion(center: center, latitudinalMeters: meters, longitudinalMeters: meters)
    }

    private func pinTitle(_ pin: DisciplineMapPin) -> String {
        if pin.records.count > 1 { return "\(pin.records.count) 条记录" }
        return pin.kind?.displayTitle(discreetMode: discreetMode, coded: true) ?? "打卡地点"
    }

    private enum MapScale: String, CaseIterable, Identifiable {
        case overview = "全览"
        case nearby = "附近"
        case city = "城市"
        case region = "区域"

        var id: Self { self }

        var meters: CLLocationDistance? {
            switch self {
            case .overview: nil
            case .nearby: 1_500
            case .city: 30_000
            case .region: 300_000
            }
        }
    }
}

private struct DisciplineMapPinDetails: View {
    @Environment(\.dismiss) private var dismiss
    let pin: DisciplineMapPin
    let discreetMode: Bool

    var body: some View {
        NavigationStack {
            List(pin.records) { entry in
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.kind.displayTitle(discreetMode: discreetMode, coded: true))
                            .font(.headline)
                        Text(entry.date, format: .dateTime.month().day().hour().minute())
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: entry.kind.displaySymbol(discreetMode: discreetMode))
                        .foregroundStyle(entry.kind.displayTint(discreetMode: discreetMode))
                }
            }
            .navigationTitle("地点记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
