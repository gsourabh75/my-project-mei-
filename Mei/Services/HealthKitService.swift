import Foundation
import HealthKit

@Observable
@MainActor
final class HealthKitService {
    var snapshot: HealthSnapshot?
    var isAuthorized = false
    var isFetching = false
    var authDenied = false

    private let store = HKHealthStore()

    private var typesToRead: Set<HKObjectType> {
        var types = Set<HKObjectType>()
        let ids: [HKQuantityTypeIdentifier] = [
            .stepCount, .activeEnergyBurned, .restingHeartRate,
            .heartRateVariabilitySDNN, .vo2Max, .oxygenSaturation,
            .distanceWalkingRunning, .appleExerciseTime, .heartRate
        ]
        for id in ids { types.insert(HKQuantityType(id)) }
        types.insert(HKCategoryType(.sleepAnalysis))
        types.insert(HKObjectType.workoutType())
        return types
    }

    func requestAuthorization() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            authDenied = true
            return
        }
        do {
            try await store.requestAuthorization(toShare: [], read: typesToRead)
            isAuthorized = true
            await fetchAll()
        } catch {
            authDenied = true
        }
    }

    func fetchAll() async {
        guard !isFetching else { return }
        isFetching = true
        defer { isFetching = false }

        let now   = Date()
        let cal   = Calendar.current
        let today = cal.startOfDay(for: now)
        let minus7 = cal.date(byAdding: .day, value: -7, to: today)!

        async let steps      = sumQuantity(.stepCount,            from: today,   to: now, unit: .count())
        async let energy     = sumQuantity(.activeEnergyBurned,   from: today,   to: now, unit: .kilocalorie())
        async let exercise   = sumQuantity(.appleExerciseTime,    from: today,   to: now, unit: .minute())
        async let distance   = sumQuantity(.distanceWalkingRunning, from: today, to: now, unit: .meterUnit(with: .kilo))
        async let weekly     = fetchWeeklyActivity(from: minus7, to: now)
        async let lastSleep  = fetchLastNightSleep()
        async let heartData  = fetchHeartMetrics(from: minus7, to: now)
        async let workouts   = fetchWorkouts(from: minus7, to: now)

        let (s, e, ex, d, wa, sl, hm, wo) = await (steps, energy, exercise, distance, weekly, lastSleep, heartData, workouts)

        snapshot = HealthSnapshot(
            fetchedAt: now,
            stepsToday: s,
            weeklyActivity: wa,
            activeEnergyToday: e,
            exerciseMinutesToday: ex,
            distanceKmToday: d,
            lastNightSleep: sl,
            weeklySleep: sl.map { [$0] } ?? [],
            heartMetrics: hm,
            recentWorkouts: wo
        )
    }

    // MARK: - Quantity helpers

    private func sumQuantity(_ id: HKQuantityTypeIdentifier, from start: Date, to end: Date, unit: HKUnit) async -> Double {
        await withCheckedContinuation { cont in
            let pred = HKQuery.predicateForSamples(withStart: start, end: end)
            let q = HKStatisticsQuery(quantityType: HKQuantityType(id), quantitySamplePredicate: pred, options: .cumulativeSum) { _, stats, _ in
                cont.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit) ?? 0)
            }
            store.execute(q)
        }
    }

    private func mostRecent(_ id: HKQuantityTypeIdentifier, from start: Date, to end: Date, unit: HKUnit) async -> Double? {
        await withCheckedContinuation { cont in
            let pred = HKQuery.predicateForSamples(withStart: start, end: end)
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            let q = HKSampleQuery(sampleType: HKQuantityType(id), predicate: pred, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let v = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit)
                cont.resume(returning: v)
            }
            store.execute(q)
        }
    }

    // MARK: - Weekly activity

    private func fetchWeeklyActivity(from start: Date, to end: Date) async -> [DailyActivity] {
        await withCheckedContinuation { cont in
            let pred     = HKQuery.predicateForSamples(withStart: start, end: end)
            let interval = DateComponents(day: 1)
            let q = HKStatisticsCollectionQuery(
                quantityType: HKQuantityType(.stepCount),
                quantitySamplePredicate: pred,
                options: .cumulativeSum,
                anchorDate: start,
                intervalComponents: interval
            )
            q.initialResultsHandler = { _, results, _ in
                var items: [DailyActivity] = []
                results?.enumerateStatistics(from: start, to: end) { stats, _ in
                    let s = stats.sumQuantity()?.doubleValue(for: .count()) ?? 0
                    items.append(DailyActivity(date: stats.startDate, steps: s, activeEnergy: 0))
                }
                cont.resume(returning: items)
            }
            store.execute(q)
        }
    }

    // MARK: - Sleep

    private func fetchLastNightSleep() async -> SleepSummary? {
        let cal  = Calendar.current
        let now  = Date()
        let prev = cal.date(byAdding: .day, value: -1, to: now)!
        let start = cal.date(bySettingHour: 18, minute: 0, second: 0, of: prev)!
        let end   = cal.date(bySettingHour: 12, minute: 0, second: 0, of: now)!

        return await withCheckedContinuation { cont in
            let pred = HKQuery.predicateForSamples(withStart: start, end: end)
            let q = HKSampleQuery(sampleType: HKCategoryType(.sleepAnalysis),
                                  predicate: pred, limit: HKObjectQueryNoLimit,
                                  sortDescriptors: nil) { _, samples, _ in
                guard let samples = samples as? [HKCategorySample], !samples.isEmpty else {
                    cont.resume(returning: nil)
                    return
                }
                var deep = 0.0, rem = 0.0, core = 0.0
                for s in samples {
                    let hrs = s.endDate.timeIntervalSince(s.startDate) / 3600
                    switch s.value {
                    case HKCategoryValueSleepAnalysis.asleepDeep.rawValue: deep += hrs
                    case HKCategoryValueSleepAnalysis.asleepREM.rawValue:  rem  += hrs
                    case HKCategoryValueSleepAnalysis.asleepCore.rawValue: core += hrs
                    default: break
                    }
                }
                let total = deep + rem + core
                guard total > 0.5 else { cont.resume(returning: nil); return }
                cont.resume(returning: SleepSummary(
                    date: samples.first?.startDate ?? start,
                    totalHours: total, deepHours: deep, remHours: rem, coreHours: core
                ))
            }
            self.store.execute(q)
        }
    }

    // MARK: - Heart metrics

    private func fetchHeartMetrics(from start: Date, to end: Date) async -> HeartMetrics {
        let bpm  = HKUnit.count().unitDivided(by: .minute())
        let vo2U = HKUnit.literUnit(with: .milli)
                        .unitDivided(by: HKUnit.gramUnit(with: .kilo))
                        .unitDivided(by: .minute())

        async let rhr  = mostRecent(.restingHeartRate,         from: start, to: end, unit: bpm)
        async let hrv  = mostRecent(.heartRateVariabilitySDNN, from: start, to: end, unit: .secondUnit(with: .milli))
        async let vo2  = mostRecent(.vo2Max,                   from: start, to: end, unit: vo2U)
        async let spo2 = mostRecent(.oxygenSaturation,         from: start, to: end, unit: .percent())

        let (r, h, v, s) = await (rhr, hrv, vo2, spo2)
        return HeartMetrics(restingHeartRate: r, hrv: h, vo2Max: v, oxygenSaturation: s)
    }

    // MARK: - Workouts

    private func fetchWorkouts(from start: Date, to end: Date) async -> [WorkoutSummary] {
        await withCheckedContinuation { cont in
            let pred = HKQuery.predicateForSamples(withStart: start, end: end)
            let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            let q = HKSampleQuery(sampleType: .workoutType(), predicate: pred,
                                  limit: 10, sortDescriptors: [sort]) { _, samples, _ in
                guard let workouts = samples as? [HKWorkout] else { cont.resume(returning: []); return }
                let results = workouts.map { w -> WorkoutSummary in
                    let cal  = w.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
                    let dist = w.statistics(for: HKQuantityType(.distanceWalkingRunning))?.sumQuantity()?.doubleValue(for: .meterUnit(with: .kilo))
                    return WorkoutSummary(
                        date: w.startDate,
                        activityType: w.workoutActivityType.displayName,
                        durationMinutes: Int(w.duration / 60),
                        calories: cal,
                        distanceKm: dist,
                        averageHeartRate: nil
                    )
                }
                cont.resume(returning: results)
            }
            self.store.execute(q)
        }
    }
}

extension HKWorkoutActivityType {
    var displayName: String {
        switch self {
        case .running:                      return "Running"
        case .cycling:                      return "Cycling"
        case .walking:                      return "Walking"
        case .swimming:                     return "Swimming"
        case .yoga:                         return "Yoga"
        case .functionalStrengthTraining:   return "Strength"
        case .highIntensityIntervalTraining: return "HIIT"
        case .hiking:                       return "Hiking"
        case .pilates:                      return "Pilates"
        case .dance:                        return "Dance"
        case .elliptical:                   return "Elliptical"
        case .rowing:                       return "Rowing"
        case .stairClimbing:                return "Stair Climbing"
        default:                            return "Workout"
        }
    }
}
