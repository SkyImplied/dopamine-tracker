import CoreLocation
import Foundation
import Observation

struct CheckInCoordinate: Codable, Equatable {
    let latitude: Double
    let longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

@MainActor
@Observable
final class CheckInLocationStore: NSObject, @preconcurrency CLLocationManagerDelegate {
    private static let enabledKey = "checkInLocations.enabled"
    private let manager = CLLocationManager()
    private let defaults: UserDefaults
    private let directory: URL
    private var locations: [String: [UUID: CheckInCoordinate]] = [:]
    private var pending: [UUID: LocationRequest] = [:]
    private var isRequestingLocation = false

    private(set) var isEnabled: Bool
    private(set) var authorizationStatus: CLAuthorizationStatus
    private(set) var lastCaptureFailed = false

    init(
        defaults: UserDefaults = .standard,
        directory: URL = URL.applicationSupportDirectory.appending(path: "CheckInLocations", directoryHint: .isDirectory)
    ) {
        self.defaults = defaults
        self.directory = directory
        isEnabled = defaults.bool(forKey: Self.enabledKey)
        authorizationStatus = manager.authorizationStatus
        super.init()

        if let data = try? Data(contentsOf: fileURL),
           let stored = try? JSONDecoder().decode([String: [UUID: CheckInCoordinate]].self, from: data) {
            locations = stored
        }
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.delegate = self
    }

    private var fileURL: URL {
        directory.appending(path: "locations-v1.json")
    }

    private var canCapture: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        defaults.set(enabled, forKey: Self.enabledKey)
        lastCaptureFailed = false
        if enabled {
            if authorizationStatus == .notDetermined {
                manager.requestWhenInUseAuthorization()
            }
        } else {
            cancelCapture()
        }
    }

    func locations(for account: String?) -> [UUID: CheckInCoordinate] {
        locations[account ?? "local", default: [:]]
    }

    func capture(for entry: CheckIn, account: String?) {
        guard isEnabled, canCapture else { return }
        pending[entry.id] = LocationRequest(scope: account ?? "local", date: entry.date)
        guard !isRequestingLocation else { return }
        isRequestingLocation = true
        manager.requestLocation()
    }

    func remove(ids: Set<UUID>, account: String?) {
        let scope = account ?? "local"
        var remaining = locations[scope, default: [:]]
        var changed = false
        for id in ids {
            if pending[id]?.scope == scope { pending.removeValue(forKey: id) }
            if remaining.removeValue(forKey: id) != nil { changed = true }
        }
        guard changed else { return }
        locations[scope] = remaining.isEmpty ? nil : remaining
        lastCaptureFailed = !write(locations)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if !canCapture { cancelCapture() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations samples: [CLLocation]) {
        guard isRequestingLocation else { return }
        isRequestingLocation = false
        let requests = pending
        pending.removeAll()
        guard isEnabled, canCapture, !requests.isEmpty else { return }

        var updated = locations
        var captured = 0
        for (id, request) in requests {
            guard let fix = samples.reversed().first(where: {
                $0.horizontalAccuracy >= 0 && CLLocationCoordinate2DIsValid($0.coordinate)
                    && abs($0.timestamp.timeIntervalSince(request.date)) <= 45
                    && abs($0.timestamp.timeIntervalSinceNow) <= 45
            }) else { continue }
            updated[request.scope, default: [:]][id] = CheckInCoordinate(
                latitude: fix.coordinate.latitude,
                longitude: fix.coordinate.longitude
            )
            captured += 1
        }
        let saved = captured > 0 && write(updated)
        if saved { locations = updated }
        lastCaptureFailed = !saved || captured != requests.count
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        guard isRequestingLocation else { return }
        lastCaptureFailed = !pending.isEmpty
        isRequestingLocation = false
        pending.removeAll()
    }

    private func cancelCapture() {
        if isRequestingLocation { manager.stopUpdatingLocation() }
        isRequestingLocation = false
        pending.removeAll()
    }

    private func write(_ updated: [String: [UUID: CheckInCoordinate]]) -> Bool {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var protectedDirectory = directory
            var resources = URLResourceValues()
            resources.isExcludedFromBackup = true
            try protectedDirectory.setResourceValues(resources)
            try JSONEncoder().encode(updated).write(to: fileURL, options: [.atomic, .completeFileProtection])
            return true
        } catch {
            return false
        }
    }

    private struct LocationRequest {
        let scope: String
        let date: Date
    }
}
