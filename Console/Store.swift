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
    @Published var appStore: AppStoreFigures?
    @Published var appStoreProblem: String?
    @Published var cloud: [ProjectUsage] = []
    @Published var cloudProblem: String?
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
        _ = await (p, d, m, c, a)
        if session.signedIn { updatedAt = Date() }
    }

    func clear() {
        people = nil; downloads = nil; marker = nil; cloud = []; appStore = nil
        peopleProblem = nil; downloadsProblem = nil; markerProblem = nil; cloudProblem = nil; appStoreProblem = nil
        updatedAt = nil
    }

    /// A request the app stopped itself: keep what is on screen, show no problem.
    private func stopped(_ e: Error) -> Bool { if case ConsoleError.cancelled = e { return true }; return false }

    private func text(_ e: Error) -> String { (e as? LocalizedError)?.errorDescription ?? "Something went wrong. Pull down to try again." }

    private func loadPeople(_ s: Session) async {
        do { people = try await s.fetch("/console/people", as: People.self); peopleProblem = nil }
        catch { if !stopped(error) { peopleProblem = text(error) } }
    }

    private func loadDownloads(_ s: Session) async {
        do { downloads = try await s.fetch("/console/downloads", as: Downloads.self); downloadsProblem = nil }
        catch { if !stopped(error) { downloadsProblem = text(error) } }
    }

    private func loadMarker(_ s: Session) async {
        do { marker = try await s.fetch("/console/marker", as: MarkerUsage.self); markerProblem = nil }
        catch { if !stopped(error) { markerProblem = text(error) } }
    }

    private func loadAppStore(_ s: Session) async {
        do { appStore = try await s.fetch("/console/appstore", as: AppStoreFigures.self); appStoreProblem = nil }
        catch { if !stopped(error) { appStoreProblem = text(error) } }
    }

    private func loadCloud(_ s: Session) async {
        do {
            let list = try await s.fetch("/console/projects", as: ProjectList.self).projects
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
