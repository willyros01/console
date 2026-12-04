// Store.swift — loads every part at once; one part failing never hides the others.
// Figures are always fetched fresh from the helper; nothing is kept between launches.
import Foundation

@MainActor
final class Store: ObservableObject {
    @Published var people: People?
    @Published var peopleProblem: String?
    @Published var downloads: Downloads?
    @Published var downloadsProblem: String?
    @Published var marker: MarkerUsage?
    @Published var markerProblem: String?
    @Published var cloudflare: CloudflareStats?
    @Published var cloudflareProblem: String?
    @Published var appStore: AppStoreFigures?
    @Published var appStoreProblem: String?
    @Published var cloud: [ProjectUsage] = []
    @Published var cloudProblem: String?
    @Published var launcher: Launcher?
    @Published var cronJobs: CronJobs?
    @Published var cronJobsProblem: String?
    /// The helper's one-line note per card (1.1.5): "people", "downloads", "marker",
    /// "cloud", "appstore", "cloudflare", "cronjobs".
    @Published var notes: [String: String] = [:]
    @Published var loading = false
    @Published var updatedAt: Date?

    static let freeHoursMonth = 50.0

    func refresh(_ session: Session) async {
        guard session.signedIn, !loading else { return }
        loading = true
        defer { loading = false }
        async let p: Void = loadPeople(session)
        async let d: Void = loadDownloads(session)
        async let m: Void = loadMarker(session)
        async let c: Void = loadCloud(session)
        async let a: Void = loadAppStore(session)
        async let f: Void = loadCloudflare(session)
        async let j: Void = loadCronJobs(session)
        async let l: Void = loadLauncher(session)
        _ = await (p, d, m, c, a, f, j, l)
        if session.signedIn { updatedAt = Date() }
    }

    func clear() {
        people = nil; downloads = nil; marker = nil; cloud = []; appStore = nil; cloudflare = nil; cronJobs = nil; launcher = nil; notes = [:]
        peopleProblem = nil; downloadsProblem = nil; markerProblem = nil; cloudProblem = nil; appStoreProblem = nil; cloudflareProblem = nil; cronJobsProblem = nil
        updatedAt = nil
    }

    /// A request the app stopped itself: keep what is on screen, show no problem.
    private func stopped(_ e: Error) -> Bool { if case ConsoleError.cancelled = e { return true }; return false }

    private func text(_ e: Error) -> String { (e as? LocalizedError)?.errorDescription ?? "Something went wrong. Pull down to try again." }

    private func loadPeople(_ s: Session) async {
        do { let (v, n) = try await s.fetchNoted("/console/people", as: People.self); people = v; notes["people"] = n; peopleProblem = nil }
        catch { if !stopped(error) { peopleProblem = text(error); notes["people"] = nil } }
    }

    private func loadDownloads(_ s: Session) async {
        do { let (v, n) = try await s.fetchNoted("/console/downloads", as: Downloads.self); downloads = v; notes["downloads"] = n; downloadsProblem = nil }
        catch { if !stopped(error) { downloadsProblem = text(error); notes["downloads"] = nil } }
    }

    private func loadMarker(_ s: Session) async {
        do { let (v, n) = try await s.fetchNoted("/console/marker", as: MarkerUsage.self); marker = v; notes["marker"] = n; markerProblem = nil }
        catch { if !stopped(error) { markerProblem = text(error); notes["marker"] = nil } }
    }

    private func loadCloudflare(_ s: Session) async {
        do { let (v, n) = try await s.fetchNoted("/console/cloudflare", as: CloudflareStats.self); cloudflare = v; notes["cloudflare"] = n; cloudflareProblem = nil }
        catch { if !stopped(error) { cloudflareProblem = text(error); notes["cloudflare"] = nil } }
    }

    private func loadAppStore(_ s: Session) async {
        do { let (v, n) = try await s.fetchNoted("/console/appstore", as: AppStoreFigures.self); appStore = v; notes["appstore"] = n; appStoreProblem = nil }
        catch { if !stopped(error) { appStoreProblem = text(error); notes["appstore"] = nil } }
    }

    /// The launcher is a convenience: if it cannot be read, the row is simply not shown.
    private func loadLauncher(_ s: Session) async {
        do { launcher = try await s.fetch("/console/launcher", as: Launcher.self) }
        catch { if !stopped(error) { launcher = nil } }
    }

    private func loadCronJobs(_ s: Session) async {
        do { let (v, n) = try await s.fetchNoted("/console/cronjobs", as: CronJobs.self); cronJobs = v; notes["cronjobs"] = n; cronJobsProblem = nil }
        catch { if !stopped(error) { cronJobsProblem = text(error); notes["cronjobs"] = nil } }
    }

    private func loadCloud(_ s: Session) async {
        do {
            let (pl, n) = try await s.fetchNoted("/console/projects", as: ProjectList.self)
            let list = pl.projects
            notes["cloud"] = n
            var got: [String: ProjectUsage] = [:]
            await withTaskGroup(of: ProjectUsage.self) { group in
                for p in list {
                    group.addTask {
                        do {
                            let u = try await s.fetch("/console/cloud", body: ["project": p.id], as: CloudUsage.self)
                            return ProjectUsage(project: p, usage: u, problem: nil)
                        } catch {
                            let msg = (error as? LocalizedError)?.errorDescription ?? "Could not be read."
                            return ProjectUsage(project: p, usage: nil, problem: msg)
                        }
                    }
                }
                for await r in group { got[r.project.id] = r }
            }
            cloud = list.compactMap { got[$0.id] }
            cloudProblem = list.isEmpty ? "No Google projects can be read yet. Run cmv.txt in Cloud Shell once." : nil
        } catch {
            if !stopped(error) { cloudProblem = text(error) }
        }
    }

    // ---- sums over all projects, for the first screen ----
    var monthHours: Double { cloud.compactMap { $0.usage?.month.hours }.reduce(0, +) }
    var todayHours: Double { cloud.compactMap { $0.usage?.today.hours }.reduce(0, +) }
    var yesterdayHours: Double { cloud.compactMap { $0.usage?.yesterday.hours }.reduce(0, +) }

    /// Paid hours per day this month, all projects together (for the chart).
    var hoursPerDay: [HoursDay] {
        var by: [String: Double] = [:]
        for p in cloud { for d in p.usage?.perDay ?? [] { by[d.day, default: 0] += d.hours } }
        return by.keys.sorted().map { HoursDay(day: $0, hours: by[$0] ?? 0) }
    }

    /// Every warning, each with its project's name; plus the shared free allowance.
    var warnings: [String] {
        var w: [String] = []
        for p in cloud {
            if let u = p.usage { w += u.warnings.map { "\(p.project.name): \($0)" } }
            else if let problem = p.problem { w.append("\(p.project.name): \(problem)") }
        }
        let pct = 100 * monthHours / Store.freeHoursMonth
        if !cloud.isEmpty && pct >= 80 {
            w.append(String(format: "All projects: %.1f of about %.0f free paid hours used this month (%.0f%%)", monthHours, Store.freeHoursMonth, pct))
        }
        return w
    }
}

// MARK: - Coloured bars (1.1.2): one colour per project / app

extension Store {
    /// Paid hours each day this month, stacked by project (projects with no paid time left out; past 6, "Others").
    var hoursSeries: (points: [StackedDayBars.Point], order: [String]) {
        let used = cloud.compactMap { p -> (String, CloudUsage)? in p.usage.map { (p.project.name, $0) } }
            .filter { $0.1.month.hours >= 0.005 }
            .sorted { $0.1.month.hours > $1.1.month.hours }
        var order = used.prefix(6).map { $0.0 }
        var points: [StackedDayBars.Point] = []
        for (i, pair) in used.enumerated() {
            let (name, u) = pair
            let label = i < 6 ? name : "Others"
            for d in u.perDay { points.append(.init(date: Show.parseDay(d.day) ?? .distantPast, series: label, value: d.hours)) }
        }
        if used.count > 6 { order.append("Others") }
        return (points, order)
    }

    /// Downloads each of the last 30 Apple days, stacked by app (apps without downloads left out).
    var downloadSeries: (points: [StackedDayBars.Point], order: [String]) {
        let apps = (appStore?.apps ?? []).filter { $0.days30 > 0 }.sorted { $0.days30 > $1.days30 }
        let order = apps.map(\.name)
        let points = apps.flatMap { a in a.daily.map { StackedDayBars.Point(date: $0.date, series: a.name, value: Double($0.downloads)) } }
        return (points, order)
    }
}

// MARK: - Daily tables (1.1.3)

/// A table: column names, one row per day (newest first), and a total row.
struct DayTable {
    struct Row: Identifiable { let day: String; let label: String; let cells: [Double]; let total: Double; var id: String { day } }
    let columns: [String]
    let rows: [Row]
    let totals: [Double]
    let grandTotal: Double
}

extension Store {
    /// Paid hours per day this month: a column per project with paid time (the rest in "Others").
    var hoursTable: DayTable? {
        let usages = cloud.compactMap { p -> (String, CloudUsage)? in p.usage.map { (p.project.name, $0) } }
        guard !usages.isEmpty else { return nil }
        let used = usages.filter { $0.1.month.hours >= 0.005 }.sorted { $0.1.month.hours > $1.1.month.hours }
        let rest = usages.filter { $0.1.month.hours < 0.005 }
        var columns = used.map { $0.0 }
        if !rest.isEmpty { columns.append("Others") }
        var byDay: [String: [Double]] = [:]
        var soFar: Set<String> = []
        for pair in usages {
            let (name, u) = pair
            let col = columns.firstIndex(of: name) ?? (columns.count - 1)
            for d in u.perDay {
                var cells = byDay[d.day] ?? Array(repeating: 0, count: columns.count)
                cells[col] += d.hours
                byDay[d.day] = cells
                if d.soFar == true { soFar.insert(d.day) }
            }
        }
        let rows = byDay.keys.sorted(by: >).map { day -> DayTable.Row in
            let cells = byDay[day] ?? []
            let label = Show.shortDay(Show.parseDay(day) ?? .distantPast) + (soFar.contains(day) ? " (so far)" : "")
            return DayTable.Row(day: day, label: label, cells: cells, total: cells.reduce(0, +))
        }
        let totals = columns.indices.map { c in rows.reduce(0) { $0 + $1.cells[c] } }
        return DayTable(columns: columns, rows: rows, totals: totals, grandTotal: totals.reduce(0, +))
    }

    /// App Store downloads per day, last 30 Apple days: only days with downloads, a column per app with downloads.
    var downloadsTable: DayTable? {
        let apps = (appStore?.apps ?? []).filter { $0.days30 > 0 }.sorted { $0.days30 > $1.days30 }
        guard !apps.isEmpty else { return nil }
        let days = (appStore?.daily ?? []).filter { $0.downloads > 0 }.map(\.day).sorted(by: >)
        let rows = days.map { day -> DayTable.Row in
            let cells = apps.map { a in Double(a.daily.first { $0.day == day }?.downloads ?? 0) }
            return DayTable.Row(day: day, label: Show.shortDay(Show.parseDay(day) ?? .distantPast), cells: cells, total: cells.reduce(0, +))
        }
        let totals = apps.map { Double($0.days30) }
        return DayTable(columns: apps.map(\.name), rows: rows, totals: totals, grandTotal: totals.reduce(0, +))
    }
}
