import CoreMotion
import Foundation
import HealthKit
import UIKit

enum AccessState: Equatable {
    case unknown
    case needsPermission
    case denied
    case unavailable
    case ready
}

@MainActor
final class StepStore: ObservableObject {
    @Published private(set) var steps = 0
    @Published private(set) var distanceMeters: Double?
    @Published private(set) var floors: Int?
    @Published private(set) var week: [DaySteps] = []
    @Published private(set) var access: AccessState = .unknown
    @Published private(set) var goal: Int
    @Published var celebrateGoal = false

    private let healthStore = HKHealthStore()
    private let pedometer = CMPedometer()
    private let defaults: UserDefaults
    private let calendar: Calendar
    private var observerQuery: HKObserverQuery?
    private var refreshTask: Task<Void, Never>?
    private var dayChangeObserver: NSObjectProtocol?
    private var usingDemo = false

    private let requestedKey = "passi.didRequestAccess"

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar
        self.goal = GoalStore.load(defaults: defaults)
        self.week = Self.emptyWeek(calendar: calendar)
    }

    func start() {
        observeDayChanges()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-PassiDemo") {
            applyDemo()
            return
        }
        #endif

        if !defaults.bool(forKey: requestedKey) {
            access = .needsPermission
            return
        }
        Task { await refreshAuthorizationAndData() }
    }

    func requestAccess() async {
        defaults.set(true, forKey: requestedKey)
        if HKHealthStore.isHealthDataAvailable() {
            let readTypes = Self.healthReadTypes
            try? await healthStore.requestAuthorization(toShare: [], read: readTypes)
        }
        await primePedometerPermission()
        await refreshAuthorizationAndData()
    }

    func refresh() async {
        #if DEBUG
        if usingDemo { return }
        #endif
        guard access == .ready else { return }
        await loadTodayAndWeek()
    }

    func updateGoal(_ newGoal: Int) {
        goal = Formatting.clampGoal(newGoal)
        GoalStore.save(goal, defaults: defaults)
        evaluateCelebration()
    }

    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func refreshAuthorizationAndData() async {
        let healthAvailable = HKHealthStore.isHealthDataAvailable()
        let motionAvailable = CMPedometer.isStepCountingAvailable()

        if !healthAvailable && !motionAvailable {
            access = .unavailable
            return
        }

        let motionStatus = CMPedometer.authorizationStatus()
        let motionDenied = motionAvailable && (motionStatus == .denied || motionStatus == .restricted)

        // HealthKit does not reveal a read denial, so a usable Health store still counts as access.
        if motionDenied && !healthAvailable {
            access = .denied
            stopLiveUpdates()
            return
        }

        if motionAvailable && motionStatus == .notDetermined && !defaults.bool(forKey: requestedKey) {
            access = .needsPermission
            return
        }

        access = .ready
        startLiveUpdates()
        await loadTodayAndWeek()
    }

    private func loadTodayAndWeek() async {
        let start = calendar.startOfDay(for: Date())
        async let healthSteps = queryHealthSum(.stepCount, unit: .count(), from: start, to: Date())
        async let healthDistance = queryHealthSum(.distanceWalkingRunning, unit: .meter(), from: start, to: Date())
        async let healthFloors = queryHealthSum(.flightsClimbed, unit: .count(), from: start, to: Date())
        async let motion = queryPedometer(from: start, to: Date())
        async let weekDays = loadWeek()

        let pedometerSample = await motion
        let healthStepValue = await healthSteps
        let healthDistanceValue = await healthDistance
        let healthFloorValue = await healthFloors
        let mergedSteps = max(Int((healthStepValue ?? 0).rounded()), pedometerSample?.steps ?? 0)

        steps = mergedSteps
        if let motionDistance = pedometerSample?.distance, motionDistance > 0 {
            distanceMeters = motionDistance
        } else if let healthDistanceValue, healthDistanceValue > 0 {
            distanceMeters = healthDistanceValue
        } else {
            distanceMeters = pedometerSample?.distance ?? healthDistanceValue
        }

        if let motionFloors = pedometerSample?.floors {
            floors = motionFloors
        } else if let healthFloorValue {
            floors = Int(healthFloorValue.rounded())
        } else {
            floors = nil
        }

        week = await weekDays
        evaluateCelebration()
    }

    private func loadWeek() async -> [DaySteps] {
        let today = calendar.startOfDay(for: Date())
        var days: [DaySteps] = []
        for offset in (0..<7).reversed() {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let next = calendar.date(byAdding: .day, value: 1, to: day) else { continue }
            let end = min(next, Date())
            let healthValue = Int(((await queryHealthSum(.stepCount, unit: .count(), from: day, to: end)) ?? 0).rounded())
            let motionValue = (await queryPedometer(from: day, to: end))?.steps ?? 0
            days.append(DaySteps(date: day, steps: max(healthValue, motionValue)))
        }
        return days
    }

    private func startLiveUpdates() {
        startPedometerUpdates()
        startHealthObserver()
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(45))
                await self?.loadTodayAndWeek()
            }
        }
    }

    private func stopLiveUpdates() {
        pedometer.stopUpdates()
        if let observerQuery {
            healthStore.stop(observerQuery)
            self.observerQuery = nil
        }
        refreshTask?.cancel()
        refreshTask = nil
    }

    private func startPedometerUpdates() {
        guard CMPedometer.isStepCountingAvailable() else { return }
        pedometer.stopUpdates()
        let start = calendar.startOfDay(for: Date())
        pedometer.startUpdates(from: start) { [weak self] data, _ in
            guard let data else { return }
            let sample = PedometerSample(data)
            Task { @MainActor in
                self?.applyLivePedometer(sample)
            }
        }
    }

    private func applyLivePedometer(_ sample: PedometerSample) {
        guard access == .ready else { return }
        steps = max(steps, sample.steps)
        if let distance = sample.distance, distance > 0 {
            distanceMeters = distance
        }
        if let floors = sample.floors {
            self.floors = floors
        }
        if let index = week.indices.last, calendar.isDateInToday(week[index].date) {
            week[index] = DaySteps(date: week[index].date, steps: max(week[index].steps, sample.steps))
        }
        evaluateCelebration()
    }

    private func startHealthObserver() {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        if let observerQuery {
            healthStore.stop(observerQuery)
        }
        let type = HKQuantityType(.stepCount)
        let query = HKObserverQuery(sampleType: type, predicate: nil) { [weak self] _, completion, _ in
            Task { @MainActor in
                await self?.loadTodayAndWeek()
                completion()
            }
        }
        observerQuery = query
        healthStore.execute(query)
    }

    private func primePedometerPermission() async {
        guard CMPedometer.isStepCountingAvailable() else { return }
        _ = await queryPedometer(from: calendar.startOfDay(for: Date()), to: Date())
    }

    private func queryPedometer(from start: Date, to end: Date) async -> PedometerSample? {
        guard CMPedometer.isStepCountingAvailable() else { return nil }
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: start, to: end) { data, _ in
                if let data {
                    continuation.resume(returning: PedometerSample(data))
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func queryHealthSum(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, from start: Date, to end: Date) async -> Double? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        let type = HKQuantityType(identifier)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, statistics, _ in
                let value = statistics?.sumQuantity()?.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            healthStore.execute(query)
        }
    }

    private func evaluateCelebration() {
        if GoalStore.shouldCelebrate(steps: steps, goal: goal, defaults: defaults, calendar: calendar) {
            GoalStore.markCelebrated(defaults: defaults, calendar: calendar)
            celebrateGoal = true
        }
    }

    private func observeDayChanges() {
        guard dayChangeObserver == nil else { return }
        dayChangeObserver = NotificationCenter.default.addObserver(
            forName: .NSCalendarDayChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.steps = 0
                self?.distanceMeters = nil
                self?.floors = nil
                self?.startPedometerUpdates()
                await self?.loadTodayAndWeek()
            }
        }
    }

    private static var healthReadTypes: Set<HKObjectType> {
        [
            HKQuantityType(.stepCount),
            HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.flightsClimbed),
        ]
    }

    private static func emptyWeek(calendar: Calendar) -> [DaySteps] {
        let today = calendar.startOfDay(for: Date())
        return (0..<7).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return DaySteps(date: day, steps: 0)
        }
    }

    #if DEBUG
    private func applyDemo() {
        usingDemo = true
        access = .ready
        steps = 8_432
        distanceMeters = 6_180
        floors = 14
        goal = GoalStore.load(defaults: defaults)
        let today = calendar.startOfDay(for: Date())
        let samples = [6_240, 9_180, 4_760, 11_020, 7_540, 10_460, 8_432]
        week = samples.enumerated().compactMap { index, value in
            guard let day = calendar.date(byAdding: .day, value: index - 6, to: today) else { return nil }
            return DaySteps(date: day, steps: value)
        }
    }
    #endif
}

private struct PedometerSample: Sendable {
    let steps: Int
    let distance: Double?
    let floors: Int?

    init(_ data: CMPedometerData) {
        steps = data.numberOfSteps.intValue
        distance = data.distance?.doubleValue
        floors = data.floorsAscended?.intValue
    }
}
