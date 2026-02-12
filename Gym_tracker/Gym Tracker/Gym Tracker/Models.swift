//
//  Models.swift
//  Gym Tracker
//
//  Created by Abhiraj Vengadesh on 2/12/26.
//

import Foundation

// MARK: - Enums

enum Goal: String, Codable, CaseIterable, Identifiable {
    case overallStrength
    case benchFocus
    case squatDeadliftFocus

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .overallStrength: return "Get stronger overall"
        case .benchFocus: return "Bench focus"
        case .squatDeadliftFocus: return "Squat & Deadlift focus"
        }
    }
}

enum ExperienceLevel: String, Codable, CaseIterable, Identifiable {
    case beginner
    case intermediate

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .beginner: return "Beginner"
        case .intermediate: return "Intermediate"
        }
    }
}

enum EquipmentType: String, Codable, CaseIterable, Identifiable {
    case home
    case gym
    case mixed

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .home: return "Home"
        case .gym: return "Gym"
        case .mixed: return "Mixed"
        }
    }
}

enum EffortRating: String, Codable, CaseIterable, Identifiable {
    case tooEasy
    case good
    case tooHard

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .tooEasy: return "Too easy"
        case .good: return "Good"
        case .tooHard: return "Too hard"
        }
    }
}

enum PlateauStatus: String, Codable {
    case onTrack
    case atRisk
    case plateau
}

// MARK: - Core models

struct UserProfile: Codable {
    var goal: Goal
    var experience: ExperienceLevel
    var equipment: EquipmentType
    var daysPerWeek: Int
    var minutesPerSession: Int
    var initialLifts: [LiftType: Double] // estimated 1RM in kg

    static let `default` = UserProfile(
        goal: .overallStrength,
        experience: .beginner,
        equipment: .gym,
        daysPerWeek: 3,
        minutesPerSession: 60,
        initialLifts: [:]
    )
}

enum LiftType: String, Codable, CaseIterable, Identifiable {
    case squat
    case bench
    case deadlift
    case overheadPress
    case row
    case pullUp
    case accessory

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .squat: return "Squat"
        case .bench: return "Bench Press"
        case .deadlift: return "Deadlift"
        case .overheadPress: return "Overhead Press"
        case .row: return "Row"
        case .pullUp: return "Pull-Up"
        case .accessory: return "Accessory"
        }
    }

    var isMainLift: Bool {
        switch self {
        case .squat, .bench, .deadlift, .overheadPress:
            return true
        default:
            return false
        }
    }
}

struct PlannedSet: Identifiable, Codable {
    let id = UUID()
    var targetWeight: Double // kg
    var targetReps: Int
}

struct LoggedSet: Identifiable, Codable {
    let id = UUID()
    var actualWeight: Double
    var actualReps: Int
    var effort: EffortRating
}

struct ExercisePlan: Identifiable, Codable {
    let id = UUID()
    var name: String
    var liftType: LiftType
    var plannedSets: [PlannedSet]
}

struct ExerciseLog: Identifiable, Codable {
    let id = UUID()
    var exercisePlanID: UUID
    var loggedSets: [LoggedSet]
}

struct TrainingDayPlan: Identifiable, Codable {
    let id = UUID()
    var title: String // e.g. "Week 1 Day 1"
    var exercises: [ExercisePlan]
}

struct WorkoutSession: Identifiable, Codable {
    let id = UUID()
    var date: Date
    var dayPlanID: UUID
    var exerciseLogs: [ExerciseLog]
    var isCompleted: Bool
}

struct Block: Identifiable, Codable {
    let id = UUID()
    var name: String // e.g. "Block 1"
    var startDate: Date
    var endDate: Date?
    var days: [TrainingDayPlan]
}

struct LiftProgress: Codable {
    var lift: LiftType
    var estimated1RMHistory: [Date: Double]
    var plateauStatus: PlateauStatus
}

// MARK: - Simple progression helper

struct ProgressionEngine {
    // Very simple estimated 1RM using Epley formula
    static func estimate1RM(weight: Double, reps: Int) -> Double {
        guard reps > 0 else { return weight }
        return weight * (1.0 + Double(reps) / 30.0)
    }

    static func nextWeight(
        currentWeight: Double,
        lastEffort: EffortRating,
        missedReps: Bool
    ) -> Double {
        switch (lastEffort, missedReps) {
        case (.tooEasy, false):
            return currentWeight * 1.025 // +2.5%
        case (.good, false):
            return currentWeight * 1.01 // +1%
        case (_, true), (.tooHard, _):
            return currentWeight * 0.95 // -5% deload
        }
    }
}
