import Foundation

struct DailyActivity: Identifiable {
    let id = UUID()
    let date: Date
    let steps: Double
    let activeEnergy: Double
}

struct SleepSummary: Identifiable {
    let id = UUID()
    let date: Date
    let totalHours: Double
    let deepHours: Double
    let remHours: Double
    let coreHours: Double
}

struct WorkoutSummary: Identifiable {
    let id = UUID()
    let date: Date
    let activityType: String
    let durationMinutes: Int
    let calories: Double
    let distanceKm: Double?
    let averageHeartRate: Double?
}

struct HeartMetrics {
    let restingHeartRate: Double?
    let hrv: Double?
    let vo2Max: Double?
    let oxygenSaturation: Double?
}

struct HealthSnapshot {
    let fetchedAt: Date
    let stepsToday: Double
    let weeklyActivity: [DailyActivity]
    let activeEnergyToday: Double
    let exerciseMinutesToday: Double
    let distanceKmToday: Double
    let lastNightSleep: SleepSummary?
    let weeklySleep: [SleepSummary]
    let heartMetrics: HeartMetrics
    let recentWorkouts: [WorkoutSummary]

    var aiContextString: String {
        var lines: [String] = []
        lines.append("=== HEALTH DATA (as of \(fetchedAt.formatted(date: .abbreviated, time: .shortened))) ===")

        lines.append("\n[TODAY'S ACTIVITY]")
        lines.append("Steps: \(Int(stepsToday))")
        lines.append("Active Energy: \(Int(activeEnergyToday)) kcal")
        lines.append("Exercise: \(Int(exerciseMinutesToday)) min")
        lines.append("Distance: \(String(format: "%.1f", distanceKmToday)) km")

        if !weeklyActivity.isEmpty {
            let avg = weeklyActivity.reduce(0) { $0 + $1.steps } / Double(weeklyActivity.count)
            lines.append("7-day Avg Steps: \(Int(avg))")
        }

        if let s = lastNightSleep {
            lines.append("\n[LAST NIGHT'S SLEEP]")
            lines.append("Total: \(String(format: "%.1f", s.totalHours)) hrs")
            if s.deepHours > 0 { lines.append("Deep: \(String(format: "%.1f", s.deepHours)) hrs") }
            if s.remHours  > 0 { lines.append("REM: \(String(format: "%.1f", s.remHours)) hrs") }
        }
        if weeklySleep.count > 1 {
            let avg = weeklySleep.reduce(0) { $0 + $1.totalHours } / Double(weeklySleep.count)
            lines.append("7-day Avg Sleep: \(String(format: "%.1f", avg)) hrs")
        }

        lines.append("\n[HEART METRICS]")
        if let v = heartMetrics.restingHeartRate { lines.append("Resting HR: \(Int(v)) bpm") }
        if let v = heartMetrics.hrv             { lines.append("HRV: \(String(format: "%.0f", v)) ms") }
        if let v = heartMetrics.vo2Max          { lines.append("VO2 Max: \(String(format: "%.1f", v)) mL/kg/min") }
        if let v = heartMetrics.oxygenSaturation { lines.append("SpO2: \(String(format: "%.0f", v * 100))%") }

        if !recentWorkouts.isEmpty {
            lines.append("\n[RECENT WORKOUTS (7 days)]")
            for w in recentWorkouts.prefix(5) {
                var line = "• \(w.date.formatted(date: .abbreviated, time: .omitted)) \(w.activityType): \(w.durationMinutes)min, \(Int(w.calories))kcal"
                if let d  = w.distanceKm      { line += ", \(String(format: "%.1f", d))km" }
                if let hr = w.averageHeartRate { line += ", avg \(Int(hr))bpm" }
                lines.append(line)
            }
        }

        return lines.joined(separator: "\n")
    }
}
