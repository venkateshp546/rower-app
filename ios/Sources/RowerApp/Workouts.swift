import CRower
import HealthKit
import UIKit

struct Workout: Codable, Identifiable {
    var id = UUID()
    var start: Date
    var end: Date
    var meters: Int
    var strokes: Int
    var kcal: Int

    var seconds: Int { Int(end.timeIntervalSince(start)) }
}

func clock(_ seconds: Int) -> String {
    String(format: "%d:%02d", seconds / 60, seconds % 60)
}

/// Live numbers, the workout in progress and the saved history.
@MainActor
final class RowModel: ObservableObject {
    @Published var rate: Float?
    @Published var pace: Int?
    @Published var power: Int?
    @Published var resistance: Int?
    @Published var meters = 0
    @Published var strokes = 0
    @Published var kcal = 0
    @Published var startedAt: Date?
    @Published var history: [Workout] = []
    @Published var message = ""

    let bluetooth = RowerBluetooth()
    private let health = HKHealthStore()
    private var last: (meters: Int?, strokes: Int?, kcal: Int?) = (nil, nil, nil)
    private var lastData = Date.distantPast
    private var lastMovement = Date.distantPast
    /// A workout is saved by itself after this long without a stroke.
    private let autoSaveAfter: TimeInterval = 60
    private let file = URL.documentsDirectory.appending(path: "workouts.json")
    /// The workout in progress, kept on disk in case iOS closes the app before it is saved.
    private let draft = URL.documentsDirectory.appending(path: "draft.json")

    init() {
        if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode([Workout].self, from: data) {
            history = saved
        }
        if let data = try? Data(contentsOf: draft), let unsaved = try? JSONDecoder().decode(Workout.self, from: data) {
            save(unsaved)
        }
        bluetooth.onSample = { [weak self] sample in
            MainActor.assumeIsolated { self?.take(sample) }
        }
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    /// How much a console counter grew. A smaller value means the console reset, so it counts from zero.
    private func gain(_ new: Int32, _ old: inout Int?) -> Int {
        guard new >= 0 else { return 0 }
        let value = Int(new)
        defer { old = value }
        guard let previous = old else { return 0 }
        return value >= previous ? value - previous : value
    }

    private func take(_ s: RowerSample) {
        lastData = Date()
        if s.stroke_rate >= 0 { rate = s.stroke_rate }
        if s.pace_s >= 0 { pace = Int(s.pace_s) }
        if s.power_w >= 0 { power = Int(s.power_w) }
        if s.resistance >= 0 { resistance = Int(s.resistance) }
        if rate == 0 { pace = nil }

        let m = gain(s.distance_m, &last.meters)
        let st = gain(s.strokes, &last.strokes)
        let k = gain(s.kcal, &last.kcal)
        if startedAt == nil {
            guard m > 0 || st > 0 else { return }
            startedAt = Date()
            message = ""
            UIApplication.shared.isIdleTimerDisabled = true
        }
        if m > 0 || st > 0 { lastMovement = Date() }
        meters += m
        strokes += st
        kcal += k
        if let workout = current(), let data = try? JSONEncoder().encode(workout) {
            try? data.write(to: draft, options: .atomic)
        }
    }

    private func tick() {
        if Date().timeIntervalSince(lastData) > 6 {
            rate = nil
            pace = nil
            power = nil
        }
        if startedAt != nil && Date().timeIntervalSince(lastMovement) > autoSaveAfter {
            finish()
        }
    }

    /// The workout so far, ending at the last stroke so idle time afterwards is not counted.
    private func current() -> Workout? {
        guard let start = startedAt else { return nil }
        return Workout(start: start, end: max(lastMovement, start.addingTimeInterval(1)), meters: meters, strokes: strokes, kcal: kcal)
    }

    func finish() {
        guard let workout = current() else { return }
        startedAt = nil
        meters = 0
        strokes = 0
        kcal = 0
        UIApplication.shared.isIdleTimerDisabled = false
        save(workout)
    }

    private func save(_ workout: Workout) {
        history.insert(workout, at: 0)
        do {
            try JSONEncoder().encode(history).write(to: file, options: .atomic)
            try? FileManager.default.removeItem(at: draft)
            message = "Saved on this iPhone"
        } catch {
            message = "Could not save: \(error.localizedDescription)"
        }
        Task { await saveToHealth(workout) }
    }

    private func saveToHealth(_ workout: Workout) async {
        var quantities: [(HKQuantityType, HKQuantity)] = []
        if workout.kcal > 0 {
            quantities.append((HKQuantityType(.activeEnergyBurned), HKQuantity(unit: .kilocalorie(), doubleValue: Double(workout.kcal))))
        }
        if #available(iOS 18.0, *), workout.meters > 0 {
            quantities.append((HKQuantityType(.distanceRowing), HKQuantity(unit: .meter(), doubleValue: Double(workout.meters))))
        }
        var share: Set<HKSampleType> = [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned)]
        if #available(iOS 18.0, *) { share.insert(HKQuantityType(.distanceRowing)) }
        do {
            try await health.requestAuthorization(toShare: share, read: [])
            let config = HKWorkoutConfiguration()
            config.activityType = .rowing
            config.locationType = .indoor
            let builder = HKWorkoutBuilder(healthStore: health, configuration: config, device: .local())
            try await builder.beginCollection(at: workout.start)
            let samples: [HKSample] = quantities
                .filter { health.authorizationStatus(for: $0.0) == .sharingAuthorized }
                .map { HKQuantitySample(type: $0.0, quantity: $0.1, start: workout.start, end: workout.end) }
            if !samples.isEmpty { try await builder.addSamples(samples) }
            try await builder.endCollection(at: workout.end)
            _ = try await builder.finishWorkout()
            message = "Saved on this iPhone and in Apple Health"
        } catch {
            message = "Saved on this iPhone. Apple Health failed: \(error.localizedDescription)"
        }
    }
}
