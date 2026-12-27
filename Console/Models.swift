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

    /// Bytes as GB: "0.42 GB", "12.5 GB", "900 GB".
    static func gb(_ bytes: Double) -> String {
        let g = bytes / 1e9
        if g >= 100 { return number(Int(g.rounded())) + " GB" }
        if g >= 10 { return String(format: "%.1f GB", g) }
        return String(format: "%.2f GB", g)
    }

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

// MARK: - App Store downloads (helper /console/appstore)

struct AppStoreFigures: Decodable {
    let ready: Bool
    let latestDay: String?
    let updatedAt: String?
    let daysKept: Int?
    let totals: Totals?
    let daily: [DayCount]?
    let apps: [AppFigures]?
    struct Totals: Decodable { let latest: Int; let days7: Int; let days30: Int; let year: Int }
}

struct DayCount: Decodable, Identifiable {
    let day: String
    let downloads: Int
    var id: String { day }
    var date: Date { Show.parseDay(day) ?? Date.distantPast }
}

struct CountryCount: Decodable, Identifiable {
    let code: String
    let downloads: Int
    var id: String { code }
    var name: String { Locale.current.localizedString(forRegionCode: code) ?? code }
    var flag: String {
        guard code.count == 2 else { return "🌐" }
        return code.uppercased().unicodeScalars.compactMap { UnicodeScalar(127397 + $0.value) }.map { String($0) }.joined()
    }
}

struct AppFigures: Decodable, Identifiable {
    let id: String
    let name: String
    let latest: Int
    let days7: Int
    let days30: Int
    let year: Int
    let updates30: Int
    let daily: [DayCount]
    let countries30: [CountryCount]
    let countriesYear: [CountryCount]
}

/// Paid hours of all projects together, one day.
struct HoursDay: Identifiable {
    let day: String
    let hours: Double
    var id: String { day }
    var date: Date { Show.parseDay(day) ?? Date.distantPast }
}

extension Show {
    /// "2026-12-01" -> midnight of Dec 1 on this device's own clock. The graphs place each
    /// bar on the device's calendar, so the day must start at the device's own midnight
    /// (1.1.3: UTC midnight was still Nov 30 in Toronto, so every bar sat one day early).
    static func parseDay(_ s: String) -> Date? {
        let p = DateFormatter()
        p.dateFormat = "yyyy-MM-dd"
        p.timeZone = .current
        p.locale = Locale(identifier: "en_US_POSIX")
        return p.date(from: s)
    }

    /// A day for table rows, from the same date the graphs use: "Dec 1".
    static func shortDay(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        f.timeZone = .current
        return f.string(from: d)
    }
}

// MARK: - Cloudflare (helper /console/cloudflare, 1.1.4)

struct CloudflareStats: Decodable {
    let day: String
    let resetsAt: String
    let today: Counts
    let limits: Limits
    let helpers: [Helper]
    let days: [Day]
    let month: Counts
    /// FIDUNIO's call relay (1.1.10): Cloudflare's own figures. Missing from older helpers.
    let relay: Relay?
    struct Relay: Decodable {
        let problem: String?
        let days: [RelayDay]?
        let bytes31: Double?
        let bytesMonth: Double?
        let bytesToday: Double?
        let freeBytes: Double?
        let stopBytes: Double?
    }
    struct RelayDay: Decodable, Identifiable { let day: String; let sent: Double; let received: Double; let bytes: Double; var id: String { day } }
    struct Counts: Decodable { let requests: Int; let errors: Int; let neurons: Int; let scans: Int }
    struct Limits: Decodable { let requests: Int; let neurons: Int }
    struct Helper: Decodable, Identifiable { let name: String; let requests: Int; let errors: Int; let cpuMs: Double; var id: String { name } }
    struct Day: Decodable, Identifiable { let day: String; let requests: Int; let errors: Int; let neurons: Int; let scans: Int; var id: String { day } }
}

/// Willy's cron-job.org jobs (1.1.5), worked out by the helper (cronjobs.js).
struct CronJobs: Decodable {
    let readAt: String
    let total: Int
    let on: Int
    let failing: Int
    let jobs: [Job]
    struct Job: Decodable, Identifiable {
        let title: String
        let on: Bool
        let result: String
        let ok: Bool?
        let lastRun: String?
        let nextRun: String?
        let seconds: Double?
        var id: String { title }
    }
}

/// The app launcher row (1.1.7). Which apps, their icons and addresses come from the
/// helper (console.js LAUNCHER), so they change without rebuilding the app.
struct Launcher: Decodable {
    let show: Bool
    let apps: [App]
    struct App: Decodable, Identifiable {
        let name: String; let icon: String; let open: String
        let app: String?            // 1.1.8: open an installed app by its app ID (The Marker, ATE)
        var id: String { name }
    }
}
