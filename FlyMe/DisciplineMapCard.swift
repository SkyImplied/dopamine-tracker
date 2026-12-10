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
        let count = pins.reduce(0) { $0 + $1.records.count }

        GlassCard(tint: .teal, padding: FlyMeSpace.lg, cornerRadius: FlyMeRadius.xl) {
            VStack(alignment: .leading, spacing: 12) {
                ModuleHeader("足迹", symbol: "map.fill", tint: .teal) {
                    HStack(spacing: 8) {
                        filters
                        locationControls
                    }
                }

                if !locationStore.isEnabled && coordinates.isEmpty {
                    VStack(spacing: 12) {
                        ModuleIconBadge(symbol: "location.viewfinder", tint: .teal, size: 42, cornerRadius: 14)
                        Button {
                            locationStore.setEnabled(true)
                        } label: {
                            Label("开启定位", systemImage: "location.fill")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                        .tint(.teal)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(Color.flyMeSubtleFill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                } else {
                    DisciplineMap(
                        pins: pins,
                        pinCount: count,
                        statusText: locationStatus(hasLocations: !coordinates.isEmpty, hasPins: !pins.isEmpty),
                        discreetMode: discreetMode
                    )
                    .id(store.activeCloudKey)
                }
            }
        }
    }

    private var filters: some View {
        Menu {
            Button("全部", systemImage: "line.3.horizontal") {
                selectedKinds = Set(CheckInKind.allCases)
            }
            Menu("仅看单项", systemImage: "scope") {
                ForEach(CheckInKind.allCases) { kind in
                    Button(kindTitle(kind), systemImage: kind.displaySymbol(discreetMode: discreetMode)) {
                        selectedKinds = [kind]
                    }
                }
            }
            Section("筛选") {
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
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .accessibilityLabel("地图指标")
        .accessibilityValue(filterTitle)
    }

    private var filterTitle: String {
        if selectedKinds.count == CheckInKind.allCases.count { return "全部" }
        if selectedKinds.count == 1, let kind = selectedKinds.first { return kindTitle(kind) }
        return "\(selectedKinds.count) 项"
    }

    private func kindTitle(_ kind: CheckInKind) -> String {
        kind.displayTitle(discreetMode: discreetMode, coded: true)
    }

    @ViewBuilder
    private var locationControls: some View {
        if !locationStore.isEnabled {
            Button("开启地点记录", systemImage: "location.slash") {
                locationStore.setEnabled(true)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.small)
        } else {
            Menu {
                if locationStore.authorizationStatus == .notDetermined {
                    Button("允许定位", systemImage: "location") {
                        locationStore.setEnabled(true)
                    }
                }
                if locationStore.authorizationStatus == .denied || locationStore.authorizationStatus == .restricted {
                    Button("系统设置", systemImage: "gear") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
                Button("关闭定位", systemImage: "location.slash", role: .destructive) {
                    locationStore.setEnabled(false)
                }
            } label: {
                Image(systemName: "location.fill")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.small)
            .tint(.teal)
            .accessibilityLabel("定位设置")
        }
    }

    private func locationStatus(hasLocations: Bool, hasPins: Bool) -> String? {
        guard locationStore.isEnabled else { return "未开启定位" }
        switch locationStore.authorizationStatus {
        case .denied, .restricted: return "无定位权限"
        case .notDetermined: return "待授权"
        default:
            if locationStore.lastCaptureFailed { return "定位重试中" }
            guard !hasPins else { return nil }
            return hasLocations ? "无匹配地点" : "暂无足迹"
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
    let pinCount: Int
    let statusText: String?
    let discreetMode: Bool
    @State private var camera: MapCameraPosition = .automatic
    @State private var scale: MapScale? = .overview
    @State private var lastCenter: CLLocationCoordinate2D?
    @State private var selection: DisciplineMapPin.ID?
    @State private var detail: DisciplineMapPin?

    var body: some View {
        VStack(spacing: 10) {
            Picker("地图视角", selection: Binding(
                get: { scale ?? .overview },
                set: { setScale($0) }
            )) {
                ForEach(MapScale.allCases) { preset in
                    Text(preset.rawValue).tag(preset)
                }
            }
            .pickerStyle(.segmented)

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
            .frame(height: 245)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(alignment: .topLeading) {
                HStack(spacing: 6) {
                    Label("\(pinCount)", systemImage: "mappin.and.ellipse")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: .capsule)

                    if let statusText {
                        Text(statusText)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial, in: .capsule)
                    }
                }
                .padding(10)
                .allowsHitTesting(false)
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
        if pin.records.count > 1 { return "\(pin.records.count)" }
        return pin.kind?.displayTitle(discreetMode: discreetMode, coded: true) ?? "足迹"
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
                HStack(spacing: 12) {
                    ModuleIconBadge(
                        symbol: entry.kind.displaySymbol(discreetMode: discreetMode),
                        tint: entry.kind.displayTint(discreetMode: discreetMode),
                        size: 34,
                        cornerRadius: 10
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.kind.displayTitle(discreetMode: discreetMode, coded: true))
                            .font(.subheadline.weight(.semibold))
                        Text(entry.date, format: .dateTime.month().day().hour().minute())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("足迹")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
