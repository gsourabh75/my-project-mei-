import SwiftUI
import Charts

struct DashboardView: View {
    @Environment(HealthKitService.self) private var healthKit

    var body: some View {
        NavigationStack {
            Group {
                if healthKit.authDenied {
                    healthDeniedState
                } else if let snap = healthKit.snapshot {
                    dashboardContent(snap)
                } else {
                    loadingState
                }
            }
            .navigationTitle("Health")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if healthKit.isAuthorized {
                        Button {
                            Task { await healthKit.fetchAll() }
                        } label: {
                            if healthKit.isFetching {
                                ProgressView().scaleEffect(0.8)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Main content

    private func dashboardContent(_ snap: HealthSnapshot) -> some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                // Today header
                todayRing(snap)

                // Activity grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    MetricCard(title: "Steps", value: "\(Int(snap.stepsToday))", unit: "today",
                               icon: "figure.walk", color: .teal)
                    MetricCard(title: "Active Energy", value: "\(Int(snap.activeEnergyToday))", unit: "kcal",
                               icon: "flame.fill", color: .orange)
                    MetricCard(title: "Exercise", value: "\(Int(snap.exerciseMinutesToday))", unit: "min",
                               icon: "bolt.heart.fill", color: .green)
                    MetricCard(title: "Distance", value: String(format: "%.1f", snap.distanceKmToday), unit: "km",
                               icon: "map.fill", color: .blue)
                }

                // Weekly steps chart
                if !snap.weeklyActivity.isEmpty {
                    weeklyStepsCard(snap.weeklyActivity)
                }

                // Sleep
                if let sleep = snap.lastNightSleep {
                    sleepCard(sleep)
                }

                // Heart metrics
                heartCard(snap.heartMetrics)

                // Recent workouts
                if !snap.recentWorkouts.isEmpty {
                    workoutsCard(snap.recentWorkouts)
                }

                Text("Refreshed \(snap.fetchedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .padding(.bottom, 8)
            }
            .padding(.horizontal)
            .padding(.top, 8)
        }
    }

    // MARK: - Today ring

    private func todayRing(_ snap: HealthSnapshot) -> some View {
        let goal = 10000.0
        let progress = min(snap.stepsToday / goal, 1.0)

        return HStack(spacing: 20) {
            ZStack {
                Circle()
                    .stroke(Color.teal.opacity(0.2), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.teal, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.8), value: progress)
                VStack(spacing: 2) {
                    Text("\(Int(progress * 100))%")
                        .font(.title3.bold())
                    Text("of goal")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 90, height: 90)

            VStack(alignment: .leading, spacing: 6) {
                Text("Today")
                    .font(.title2.bold())
                Label("\(Int(snap.stepsToday)) / 10,000 steps", systemImage: "figure.walk")
                    .font(.subheadline)
                    .foregroundStyle(.teal)
                Label("\(Int(snap.activeEnergyToday)) kcal burned", systemImage: "flame.fill")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
                Label("\(Int(snap.exerciseMinutesToday)) min active", systemImage: "bolt.heart.fill")
                    .font(.subheadline)
                    .foregroundStyle(.green)
            }
            Spacer()
        }
        .padding()
        .background(.fill.secondary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Weekly steps chart

    private func weeklyStepsCard(_ activity: [DailyActivity]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("7-Day Steps", systemImage: "chart.bar.fill")
                .font(.headline)
                .foregroundStyle(.teal)
            Chart(activity) { day in
                BarMark(
                    x: .value("Day", day.date, unit: .day),
                    y: .value("Steps", day.steps)
                )
                .foregroundStyle(.teal.gradient)
                .cornerRadius(4)
            }
            .frame(height: 120)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow))
                }
            }
            .chartYAxis {
                AxisMarks(position: .trailing) { value in
                    AxisValueLabel {
                        if let v = value.as(Double.self) {
                            Text(v >= 1000 ? "\(Int(v/1000))k" : "\(Int(v))")
                                .font(.caption2)
                        }
                    }
                }
            }
        }
        .padding()
        .background(.fill.secondary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Sleep card

    private func sleepCard(_ sleep: SleepSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Last Night's Sleep", systemImage: "moon.stars.fill")
                .font(.headline)
                .foregroundStyle(.indigo)

            HStack(alignment: .bottom, spacing: 4) {
                Text(String(format: "%.1f", sleep.totalHours))
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundStyle(.indigo)
                Text("hrs")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
                Spacer()
                if sleep.totalHours >= 7 {
                    Label("Good", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Label("Low", systemImage: "exclamationmark.circle.fill").foregroundStyle(.orange)
                }
            }

            HStack(spacing: 12) {
                if sleep.deepHours > 0 {
                    SleepStageChip(label: "Deep", hours: sleep.deepHours, color: .indigo)
                }
                if sleep.remHours > 0 {
                    SleepStageChip(label: "REM", hours: sleep.remHours, color: .purple)
                }
                if sleep.coreHours > 0 {
                    SleepStageChip(label: "Core", hours: sleep.coreHours, color: .blue)
                }
            }
        }
        .padding()
        .background(.fill.secondary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Heart metrics card

    private func heartCard(_ metrics: HeartMetrics) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Heart & Fitness", systemImage: "heart.fill")
                .font(.headline)
                .foregroundStyle(.red)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                if let v = metrics.restingHeartRate {
                    HeartMetricTile(label: "Resting HR", value: "\(Int(v))", unit: "bpm", color: .red)
                }
                if let v = metrics.hrv {
                    HeartMetricTile(label: "HRV", value: String(format: "%.0f", v), unit: "ms", color: .pink)
                }
                if let v = metrics.vo2Max {
                    HeartMetricTile(label: "VO₂ Max", value: String(format: "%.1f", v), unit: "mL/kg/min", color: .orange)
                }
                if let v = metrics.oxygenSaturation {
                    HeartMetricTile(label: "SpO₂", value: String(format: "%.0f", v * 100), unit: "%", color: .blue)
                }
            }

            if metrics.restingHeartRate == nil && metrics.hrv == nil && metrics.vo2Max == nil {
                Text("No heart data available. Wear your Apple Watch to collect metrics.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.fill.secondary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Workouts card

    private func workoutsCard(_ workouts: [WorkoutSummary]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Recent Workouts", systemImage: "figure.run")
                .font(.headline)
                .foregroundStyle(.green)

            ForEach(workouts.prefix(5)) { w in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(w.activityType).font(.subheadline.bold())
                        Text(w.date.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(w.durationMinutes) min").font(.subheadline.bold())
                        Text("\(Int(w.calories)) kcal").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                if w.id != workouts.prefix(5).last?.id {
                    Divider()
                }
            }
        }
        .padding()
        .background(.fill.secondary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - States

    private var loadingState: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text("Loading health data…").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var healthDeniedState: some View {
        VStack(spacing: 16) {
            Image(systemName: "heart.slash.fill")
                .font(.system(size: 60))
                .foregroundStyle(.red.opacity(0.6))
            Text("Health Access Required")
                .font(.title2.bold())
            Text("Mei needs HealthKit access to show your fitness data. Enable it in Settings > Privacy & Security > Health.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.teal)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Sub-components

struct MetricCard: View {
    let title: String
    let value: String
    let unit: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.caption.bold())
                .foregroundStyle(color)
            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct SleepStageChip: View {
    let label: String
    let hours: Double
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(label).font(.caption2.bold()).foregroundStyle(color)
            Text(String(format: "%.1fh", hours)).font(.caption.bold())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct HeartMetricTile: View {
    let label: String
    let value: String
    let unit: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .lastTextBaseline, spacing: 2) {
                Text(value).font(.title3.bold()).foregroundStyle(color)
                Text(unit).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }
}
