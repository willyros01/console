// Models.swift — the helper's answers, exactly as worker/src/console.js sends them.
import Foundation

struct People: Decodable {
    let publicMembers: Int
    let people: Int
    let seenToday: Int
    let seen7: Int
    let notSeen: Int
    let lastSeen: [Person]
}

struct Person: Decodable, Identifiable {
    let name: String
    let groups: [String]
    let lastSeen: String?
    var id: String { name + "|" + groups.joined(separator: ",") + "|" + (lastSeen ?? "") }
}

struct Downloads: Decodable {
    let today: String
    let yesterday: String
    let apps: [AppClicks]
    let totals: Totals
    struct Totals: Decodable { let today: Int; let yesterday: Int; let total: Int }
}

struct AppClicks: Decodable, Identifiable {
    let app: String
    let today: Int
    let yesterday: Int
    let total: Int
    var id: String { app }
}

struct MarkerUsage: Decodable {
    let today: Period
    let yesterday: Period
    let lifetime: Lifetime
    let countedSince: String
    struct Period: Decodable {
        let day: String
        let setups: Int
        let signedIn: Int
        let guests: Int
        let cardsPosted: Int
        let courses: [Course]
    }
    struct Lifetime: Decodable { let setups: Int; let signedIn: Int; let guests: Int; let cardsPosted: Int }
    struct Course: Decodable, Identifiable {
        let name: String
        let cardsPosted: Int
        let searchedPicks: Int
        var id: String { name }
    }
}

struct ProjectList: Decodable { let projects: [Project] }
struct Project: Decodable, Identifiable, Hashable { let id: String; let name: String }

struct CloudUsage: Decodable {
    let project: String
    let asOf: String
    let today: Day
    let yesterday: Day
    let month: Month
    let perDay: [PerDay]
    let warnings: [String]
    struct Day: Decodable { let day: String; let hours: Double; let functions: [Fn]; let db: Db }
    struct Month: Decodable { let from: String; let hours: Double; let functions: [Fn] }
    struct PerDay: Decodable, Identifiable { let day: String; let hours: Double; let soFar: Bool?; var id: String { day } }
    struct Fn: Decodable, Identifiable { let name: String; let runs: Int; let hours: Double; var id: String { name } }
    struct Db: Decodable { let reads: Int; let writes: Int; let deletes: Int }
}

/// One project's figures, or why they are missing.
struct ProjectUsage: Identifiable {
    let project: Project
    let usage: CloudUsage?
    let problem: String?
    var id: String { project.id }
}

enum Show {
    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let isoPlain = ISO8601DateFormatter()

    static func date(_ s: String?) -> Date? {
        guard let s else { return nil }
        return iso.date(from: s) ?? isoPlain.date(from: s)
    }

    static func clock(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        f.amSymbol = "am"; f.pmSymbol = "pm"
        return f.string(from: d)
    }

    /// "Today 4:12 pm", "Yesterday 9:03 am", "5 days ago", "Not seen yet".
    static func seen(_ s: String?) -> String {
        guard let d = date(s) else { return "Not seen yet" }
        let cal = Calendar.current
        if cal.isDateInToday(d) { return "Today \(clock(d))" }
        if cal.isDateInYesterday(d) { return "Yesterday \(clock(d))" }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: Date())).day ?? 0
        return "\(days) days ago"
    }

    static func hours(_ h: Double) -> String { String(format: "%.2f h", h) }

    static func number(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f.string(from: NSNumber(value: n)) ?? String(n)
    }

    /// "2026-12-02" -> "Dec 2".
    static func day(_ s: String) -> String {
        let p = DateFormatter(); p.dateFormat = "yyyy-MM-dd"; p.timeZone = TimeZone(identifier: "America/Toronto")
        guard let d = p.date(from: s) else { return s }
        let f = DateFormatter(); f.dateFormat = "MMM d"; f.timeZone = TimeZone(identifier: "America/Toronto")
        return f.string(from: d)
    }
}
