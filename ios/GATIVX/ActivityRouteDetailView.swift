import SwiftUI
import MapKit
import CoreLocation

private struct GATIVXRouteSplit: Identifiable {
    let id: Int
    let distanceMeters: Double
    let seconds: Double

    var paceText: String {
        guard distanceMeters > 0 else { return "—" }
        let secondsPerKm = seconds / (distanceMeters / 1000)
        let minutes = Int(secondsPerKm) / 60
        let remainder = Int(secondsPerKm) % 60
        return String(format: "%d:%02d /km", minutes, remainder)
    }

    var distanceText: String {
        distanceMeters >= 999.5
            ? String(format: "%.0f m", distanceMeters)
            : String(format: "%.0f m", distanceMeters)
    }
}

struct ActivityRouteDetailView: View {
    let activity: String
    let startedAt: Date
    let finishedAt: Date
    let steps: Int?
    let routePoints: [GATIVXRoutePoint]
    let motionDistanceMeters: Double?

    @State private var replayProgress = 1.0

    private var durationSeconds: Double {
        max(0, finishedAt.timeIntervalSince(startedAt))
    }

    private var routeDistanceMeters: Double {
        guard routePoints.count > 1 else { return 0 }
        return zip(routePoints, routePoints.dropFirst()).reduce(0.0) { total, pair in
            guard !pair.1.breakBefore else { return total }
            let a = CLLocation(latitude: pair.0.latitude, longitude: pair.0.longitude)
            let b = CLLocation(latitude: pair.1.latitude, longitude: pair.1.longitude)
            return total + b.distance(from: a)
        }
    }

    private var averagePaceText: String {
        guard routeDistanceMeters > 0 else { return "—" }
        let secondsPerKm = durationSeconds / (routeDistanceMeters / 1000)
        return String(format: "%d:%02d", Int(secondsPerKm) / 60, Int(secondsPerKm) % 60)
    }

    private var averageSpeedText: String {
        guard durationSeconds > 0, routeDistanceMeters > 0 else { return "—" }
        return String(format: "%.1f km/h", routeDistanceMeters / durationSeconds * 3.6)
    }

    private var averageAccuracyText: String {
        let values = routePoints.map(\.horizontalAccuracy).filter { $0 >= 0 }
        guard !values.isEmpty else { return "Unavailable" }
        let sorted = values.sorted()
        let median = sorted[sorted.count / 2]
        return String(format: "Typical ±%.0f m", median)
    }

    private var visiblePoints: [GATIVXRoutePoint] {
        guard !routePoints.isEmpty else { return [] }
        let count = max(1, min(routePoints.count, Int(ceil(Double(routePoints.count) * replayProgress))))
        return Array(routePoints.prefix(count))
    }

    private var visibleSegments: [[CLLocationCoordinate2D]] {
        var result: [[CLLocationCoordinate2D]] = []
        var current: [CLLocationCoordinate2D] = []
        for point in visiblePoints {
            if point.breakBefore, !current.isEmpty {
                result.append(current)
                current = []
            }
            current.append(CLLocationCoordinate2D(latitude: point.latitude, longitude: point.longitude))
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    private var mapRegion: MKCoordinateRegion {
        guard let first = routePoints.first else {
            return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 15.8497, longitude: 74.4977),
                                      span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02))
        }
        let latitudes = routePoints.map(\.latitude)
        let longitudes = routePoints.map(\.longitude)
        let minLat = latitudes.min() ?? first.latitude
        let maxLat = latitudes.max() ?? first.latitude
        let minLon = longitudes.min() ?? first.longitude
        let maxLon = longitudes.max() ?? first.longitude
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: max(0.006, (maxLat - minLat) * 1.5),
                                   longitudeDelta: max(0.006, (maxLon - minLon) * 1.5))
        )
    }

    private var splits: [GATIVXRouteSplit] {
        guard routePoints.count > 1 else { return [] }
        var result: [GATIVXRouteSplit] = []
        var splitDistance = 0.0
        var splitSeconds = 0.0
        var splitNumber = 1

        func appendSplit() {
            guard splitDistance > 0 else { return }
            result.append(GATIVXRouteSplit(id: splitNumber, distanceMeters: splitDistance, seconds: splitSeconds))
            splitNumber += 1
            splitDistance = 0
            splitSeconds = 0
        }

        for index in 1..<routePoints.count {
            let previous = routePoints[index - 1]
            let current = routePoints[index]
            if current.breakBefore {
                appendSplit()
                continue
            }
            let a = CLLocation(latitude: previous.latitude, longitude: previous.longitude)
            let b = CLLocation(latitude: current.latitude, longitude: current.longitude)
            let segmentDistance = b.distance(from: a)
            guard segmentDistance > 0 else { continue }
            let segmentSeconds = max(0, current.timestamp.timeIntervalSince(previous.timestamp))
            var remainingDistance = segmentDistance
            while remainingDistance > 0 {
                let needed = 1000 - splitDistance
                let portion = min(remainingDistance, needed)
                splitSeconds += segmentSeconds * (portion / segmentDistance)
                splitDistance += portion
                remainingDistance -= portion
                if splitDistance >= 999.999 {
                    appendSplit()
                }
            }
        }
        appendSplit()
        return result
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(activity.uppercased())
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text(startedAt.formatted(date: .complete, time: .shortened))
                        .font(.headline)
                    Text("Recorded by GATIVX GPS")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    metricCard("DISTANCE", value: String(format: "%.2f km", routeDistanceMeters / 1000), symbol: "point.topleft.down.to.point.bottomright.curvepath")
                    metricCard("DURATION", value: durationText, symbol: "clock")
                    metricCard("AVG PACE", value: averagePaceText + (averagePaceText == "—" ? "" : " /km"), symbol: "figure.walk")
                    metricCard("AVG SPEED", value: averageSpeedText, symbol: "speedometer")
                }

                if !routePoints.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("YOUR ROUTE").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                            Spacer()
                            Text("\(routePoints.count.formatted()) GPS points").font(.caption2).foregroundStyle(.secondary)
                        }
                        Map(initialPosition: .region(mapRegion)) {
                            ForEach(visibleSegments.indices, id: \.self) { index in
                                if visibleSegments[index].count > 1 {
                                    MapPolyline(coordinates: visibleSegments[index])
                                        .stroke(.orange, lineWidth: 6)
                                }
                            }
                            if let first = routePoints.first {
                                Annotation("START", coordinate: CLLocationCoordinate2D(latitude: first.latitude, longitude: first.longitude), anchor: .bottom) {
                                    Text("START").font(.system(size: 10, weight: .heavy)).padding(.horizontal, 7).padding(.vertical, 5).background(.green, in: Capsule()).foregroundStyle(.white)
                                }
                            }
                            if let last = visiblePoints.last, replayProgress >= 1 {
                                Annotation("FINISH", coordinate: CLLocationCoordinate2D(latitude: last.latitude, longitude: last.longitude), anchor: .bottom) {
                                    Text("FINISH").font(.system(size: 10, weight: .heavy)).padding(.horizontal, 7).padding(.vertical, 5).background(.orange, in: Capsule()).foregroundStyle(.white)
                                }
                            }
                        }
                        .mapStyle(.standard(elevation: .realistic))
                        .mapControls { MapCompass(); MapScaleView() }
                        .frame(height: 310)
                        .clipShape(RoundedRectangle(cornerRadius: 18))

                        HStack {
                            Label(averageAccuracyText, systemImage: "location.circle")
                            Spacer()
                            Button {
                                replayProgress = 0
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(80))
                                    withAnimation(.linear(duration: 10)) { replayProgress = 1 }
                                }
                            } label: {
                                Label("Replay route", systemImage: "play.circle.fill")
                            }
                            .font(.subheadline.weight(.semibold))
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        Slider(value: $replayProgress, in: 0...1)
                            .tint(.orange)
                        HStack {
                            Text("START")
                            Spacer()
                            Text("FINISH")
                        }
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                    }
                } else {
                    ContentUnavailableView("No GPS route recorded", systemImage: "map", description: Text("This activity has no saved GPS points. Distance and route details are not estimated."))
                }

                if !splits.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("PACE SPLITS").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        HStack {
                            Text("KM").frame(maxWidth: .infinity, alignment: .leading)
                            Text("DISTANCE").frame(maxWidth: .infinity, alignment: .trailing)
                            Text("PACE").frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                        ForEach(splits) { split in
                            HStack {
                                Text(String(format: "%02d", split.id)).frame(maxWidth: .infinity, alignment: .leading)
                                Text(split.distanceText).frame(maxWidth: .infinity, alignment: .trailing)
                                Text(split.paceText).monospacedDigit().frame(maxWidth: .infinity, alignment: .trailing)
                            }
                            .font(.subheadline.monospacedDigit())
                            Divider()
                        }
                    }
                    .padding()
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("ACTIVITY DETAILS").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                    detailRow("Steps", value: steps.map { $0.formatted() } ?? "Not available")
                    detailRow("iPhone motion distance", value: motionDistanceMeters.map { String(format: "%.2f km", $0 / 1000) } ?? "Not available")
                    detailRow("GPS route distance", value: String(format: "%.2f km", routeDistanceMeters / 1000))
                    detailRow("GPS points", value: routePoints.count.formatted())
                    detailRow("GPS accuracy", value: averageAccuracyText)
                    Text("Elevation is not shown because this recording does not currently store a verified elevation profile.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .padding()
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
            }
            .padding()
        }
        .navigationTitle("Activity")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var durationText: String {
        let seconds = Int(durationSeconds)
        return String(format: "%d:%02d:%02d", seconds / 3600, (seconds % 3600) / 60, seconds % 60)
    }

    private func metricCard(_ title: String, value: String, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 22, weight: .bold, design: .rounded)).minimumScaleFactor(0.7).lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func detailRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}
