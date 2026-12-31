import Foundation
import HealthKit

/// Reads steps, distance, and floors from Health, which also includes Apple Watch.
/// Every call fails softly: without the HealthKit entitlement (SideInstaller builds) the app keeps using the motion sensor.
final class HealthSteps: Sendable {
    private let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private static var readTypes: Set<HKObjectType> {
        [HKQuantityType(.stepCount), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.flightsClimbed)]
    }

    /// Shows the Health permission sheet the first time. Health never reveals whether read access was granted.
    func requestAccess() async -> Bool {
        guard Self.isAvailable else { return false }
        do {
            try await store.requestAuthorization(toShare: [], read: Self.readTypes)
            return true
        } catch {
            return false
        }
    }

    /// Daily totals for the `days` days ending today, oldest first. Nil when Health cannot be read.
    func dailyTotals(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, days: Int, calendar: Calendar) async -> [DaySteps]? {
        guard Self.isAvailable else { return nil }
        let today = calendar.startOfDay(for: Date())
        guard let start = calendar.date(byAdding: .day, value: -(days - 1), to: today) else { return nil }
        let type = HKQuantityType(identifier)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)

        return await withCheckedContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
                anchorDate: start,
                intervalComponents: DateComponents(day: 1)
            )
            query.initialResultsHandler = { _, collection, _ in
                guard let collection else {
                    continuation.resume(returning: nil)
                    return
                }
                var result: [DaySteps] = []
                var day = start
                while day <= today {
                    let next = calendar.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86_400)
                    let sum = collection.statistics(for: day)?.sumQuantity()?.doubleValue(for: unit) ?? 0
                    result.append(DaySteps(date: day, steps: Int(sum.rounded())))
                    day = next
                }
                continuation.resume(returning: result)
            }
            store.execute(query)
        }
    }

    /// Calls `onChange` whenever Health receives new step samples, including while the app is open.
    func observeSteps(onChange: @escaping @Sendable () -> Void) -> HKObserverQuery? {
        guard Self.isAvailable else { return nil }
        let query = HKObserverQuery(sampleType: HKQuantityType(.stepCount), predicate: nil) { _, completion, _ in
            onChange()
            completion()
        }
        store.execute(query)
        return query
    }

    func stop(_ query: HKObserverQuery?) {
        if let query { store.stop(query) }
    }
}
