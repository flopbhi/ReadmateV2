//
//  Views.swift
//  Gym Tracker
//
//  Created by Abhiraj Vengadesh on 2/12/26.
//

import SwiftUI

struct RootTabView: View {
    @State private var profile = UserProfile.default
    @State private var currentBlock: Block? = nil
    @State private var sessions: [WorkoutSession] = []

    var body: some View {
        TabView {
            TodayView(currentBlock: $currentBlock, sessions: $sessions)
                .tabItem {
                    Label("Today", systemImage: "figure.strengthtraining.traditional")
                }

            ProgressViewScreen(sessions: sessions)
                .tabItem {
                    Label("Progress", systemImage: "chart.line.uptrend.xyaxis")
                }

            PlateauInsightsView(sessions: sessions)
                .tabItem {
                    Label("Insights", systemImage: "brain.head.profile")
                }

            SettingsView(profile: $profile)
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
        }
        .onAppear {
            if currentBlock == nil {
                currentBlock = MockData.sampleBlock(profile: profile)
            }
        }
    }
}

// MARK: - Today

struct TodayView: View {
    @Binding var currentBlock: Block?
    @Binding var sessions: [WorkoutSession]

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                if let block = currentBlock {
                    Text(block.name)
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Text("Today's Workout")
                        .font(.largeTitle.bold())

                    if let todayPlan = block.days.first {
                        NavigationLink {
                            WorkoutDetailView(dayPlan: todayPlan, sessions: $sessions)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(todayPlan.title)
                                    .font(.headline)
                                Text("\(todayPlan.exercises.count) exercises")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                    } else {
                        Text("No workout planned for today.")
                    }
                } else {
                    Text("No block yet. Go to Settings to set up your profile.")
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Home")
        }
    }
}

// MARK: - Workout detail (very simple v1)

struct WorkoutDetailView: View {
    let dayPlan: TrainingDayPlan
    @Binding var sessions: [WorkoutSession]

    @State private var effort: EffortRating = .good

    var body: some View {
        List {
            Section("Exercises") {
                ForEach(dayPlan.exercises) { exercise in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(exercise.name)
                            .font(.headline)
                        Text("\(exercise.plannedSets.count) sets")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("How did it feel?") {
                Picker("Effort", selection: $effort) {
                    ForEach(EffortRating.allCases) { rating in
                        Text(rating.displayName).tag(rating)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .navigationTitle(dayPlan.title)
        .toolbar {
            Button("Complete") {
                // For now just append an empty session
                let session = WorkoutSession(
                    id: UUID(),
                    date: Date(),
                    dayPlanID: dayPlan.id,
                    exerciseLogs: [],
                    isCompleted: true
                )
                sessions.append(session)
            }
        }
    }
}

// MARK: - Progress screen placeholder

struct ProgressViewScreen: View {
    let sessions: [WorkoutSession]

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Progress")
                    .font(.largeTitle.bold())

                Text("Charts and lift trends will go here.")
                    .foregroundStyle(.secondary)

                Spacer()
            }
            .padding()
        }
    }
}

// MARK: - Plateau insights placeholder

struct PlateauInsightsView: View {
    let sessions: [WorkoutSession]

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Insights")
                    .font(.largeTitle.bold())
                Text("Plateau detection and recommendations will go here.")
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding()
        }
    }
}

// MARK: - Settings / Onboarding (very simple)

struct SettingsView: View {
    @Binding var profile: UserProfile

    var body: some View {
        NavigationStack {
            Form {
                Section("Goal") {
                    Picker("Goal", selection: $profile.goal) {
                        ForEach(Goal.allCases) { goal in
                            Text(goal.displayName).tag(goal)
                        }
                    }
                }

                Section("Experience") {
                    Picker("Experience", selection: $profile.experience) {
                        ForEach(ExperienceLevel.allCases) { level in
                            Text(level.displayName).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Equipment") {
                    Picker("Equipment", selection: $profile.equipment) {
                        ForEach(EquipmentType.allCases) { eq in
                            Text(eq.displayName).tag(eq)
                        }
                    }
                }

                Section("Schedule") {
                    Stepper("Days per week: \(profile.daysPerWeek)", value: $profile.daysPerWeek, in: 2...6)
                    Stepper("Minutes per session: \(profile.minutesPerSession)", value: $profile.minutesPerSession, in: 30...120, step: 10)
                }
            }
            .navigationTitle("Settings")
        }
    }
}

// MARK: - Mock data to play with

struct MockData {
    static func sampleBlock(profile: UserProfile) -> Block {
        let mainSquat = ExercisePlan(
            name: "Back Squat",
            liftType: .squat,
            plannedSets: [
                PlannedSet(targetWeight: 80, targetReps: 5),
                PlannedSet(targetWeight: 80, targetReps: 5),
                PlannedSet(targetWeight: 80, targetReps: 5)
            ]
        )

        let accessoryRow = ExercisePlan(
            name: "Barbell Row",
            liftType: .row,
            plannedSets: [
                PlannedSet(targetWeight: 50, targetReps: 8),
                PlannedSet(targetWeight: 50, targetReps: 8),
                PlannedSet(targetWeight: 50, targetReps: 8)
            ]
        )

        let day1 = TrainingDayPlan(
            title: "Week 1 Day 1",
            exercises: [mainSquat, accessoryRow]
        )

        return Block(
            name: "Block 1",
            startDate: Date(),
            endDate: nil,
            days: [day1]
        )
    }
}
