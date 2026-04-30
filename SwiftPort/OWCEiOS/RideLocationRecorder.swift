import CoreLocation
import Foundation
import OWCECore

@MainActor
final class RideLocationRecorder: NSObject, CLLocationManagerDelegate {
    var onLocation: ((RideLocationPoint) -> Void)?
    var onAuthorizationChanged: ((CLAuthorizationStatus) -> Void)?
    var onError: ((String) -> Void)?

    private let manager = CLLocationManager()
    private var isRunning = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = 5
        manager.activityType = .fitness
        manager.pausesLocationUpdatesAutomatically = false
    }

    var authorizationStatus: CLAuthorizationStatus {
        manager.authorizationStatus
    }

    func start() {
        isRunning = true

        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestAlwaysAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            startUpdatingLocation()
        case .denied, .restricted:
            onError?("Location permission is disabled for ride route recording.")
        @unknown default:
            onError?("Location permission is unavailable.")
        }
    }

    func stop() {
        isRunning = false
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
        manager.showsBackgroundLocationIndicator = false
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus

        Task { @MainActor in
            onAuthorizationChanged?(status)

            if isRunning {
                switch status {
                case .authorizedAlways, .authorizedWhenInUse:
                    startUpdatingLocation()
                case .denied, .restricted:
                    onError?("Location permission is disabled for ride route recording.")
                case .notDetermined:
                    break
                @unknown default:
                    onError?("Location permission is unavailable.")
                }
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let points = locations.compactMap(RideLocationPoint.init(location:))
        guard !points.isEmpty else {
            return
        }

        Task { @MainActor in
            for point in points {
                onLocation?(point)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let message = error.localizedDescription

        Task { @MainActor in
            onError?(message)
        }
    }

    private func startUpdatingLocation() {
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
    }
}

private extension RideLocationPoint {
    init?(location: CLLocation) {
        guard location.horizontalAccuracy >= 0 else {
            return nil
        }

        self.init(
            timestamp: location.timestamp,
            latitude: location.coordinate.latitude,
            longitude: location.coordinate.longitude,
            altitude: location.verticalAccuracy >= 0 ? location.altitude : nil,
            horizontalAccuracy: location.horizontalAccuracy,
            verticalAccuracy: location.verticalAccuracy >= 0 ? location.verticalAccuracy : nil,
            speedMetersPerSecond: location.speed >= 0 ? location.speed : nil,
            courseDegrees: location.course >= 0 ? location.course : nil
        )
    }
}
