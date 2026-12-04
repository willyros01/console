// DetailViews.swift — the screens one tap below the first screen.
import SwiftUI
import Charts

// MARK: - Google Cloud: all projects, then one project

struct CloudView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        List {
            Section {
                HStack(alignment: .top) {
                    Tile(value: Show.hours(store.monthHours), label: "Paid this month, all projects")
                    Tile(value: String(format: "%.0f h", Store.freeHoursMonth), label: "Free, about")
                }
                UsageBar(used: store.monthHours, limit: Store.freeHoursMonth, tint: Palette.cloud)
                if store.hoursPerDay.count > 1 {
                    DayBars(points: store.hoursPerDay.map { DayBars.Point(date: $0.date, value: $0.hours) }, tint: Palette.cloud, unit: "Paid hours")
                }
            } header: { Text("Paid hours each day").font(.title3.bold()) }
            Section {
                ForEach(store.cloud) { p in
                    if let u = p.usage {
                        NavigationLink { ProjectView(name: p.project.name, usage: u) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(p.project.name).font(.title3.bold())
                                Text("Month \(Show.hours(u.month.hours)) · today \(Show.hours(u.today.hours))")
                                    .font(.title3)
                                    .foregroundStyle(u.warnings.isEmpty ? Color.primary : Palette.warn)
                            }
                            .padding(.vertical, 4)
                        }
                        .accessibilityIdentifier("project-\(p.project.id)")
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(p.project.name).font(.title3.bold())
                            Problem(text: p.problem ?? "Could not be read.")
                        }
                    }
                }
            } header: { Text("Projects").font(.title3.bold()) }
        }
        .navigationTitle("Google Cloud")
    }
}

struct ProjectView: View {
    let name: String
    let usage: CloudUsage

    var body: some View {
        List {
            if !usage.warnings.isEmpty {
                Section {
                    ForEach(usage.warnings, id: \.self) { Problem(text: $0) }
                }
            }
            Section {
                DayBars(points: usage.perDay.map { DayBars.Point(date: Show.parseDay($0.day) ?? .distantPast, value: $0.hours) },
                        tint: Palette.cloud, unit: "Paid hours")
                Row(label: "This month", value: Show.hours(usage.month.hours))
            } header: { Text("Paid hours each day").font(.title3.bold()) }
            DaySection(title: "Today so far", day: usage.today)
            DaySection(title: "Yesterday (\(Show.day(usage.yesterday.day)))", day: usage.yesterday)
            Section {
                ForEach(usage.month.functions) { f in
                    Row(label: f.name, value: "\(Show.number(f.runs)) runs · \(Show.hours(f.hours))")
                }
                if usage.month.functions.isEmpty { Text("No functions ran.").font(.title3).foregroundStyle(.secondary) }
            } header: { Text("Functions this month").font(.title3.bold()) }
            Section {
                Text("Hours, not dollars. Google's figures lag about 5 to 10 minutes.")
                    .font(.body).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(name)
    }
}

struct DaySection: View {
    let title: String
    let day: CloudUsage.Day

    var body: some View {
        Section {
            Row(label: "Paid hours", value: Show.hours(day.hours))
            ForEach(day.functions) { f in
                Row(label: f.name, value: "\(Show.number(f.runs)) runs · \(Show.hours(f.hours))")
            }
            Row(label: "Database reads", value: Show.number(day.db.reads))
            Row(label: "Database writes", value: Show.number(day.db.writes))
            Row(label: "Database deletes", value: Show.number(day.db.deletes))
        } header: { Text(title).font(.title3.bold()) }
    }
}

// MARK: - App Store: all apps, then one app

struct AppStoreView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        List {
            if let a = store.appStore, let t = a.totals {
                Section {
                    HStack(alignment: .top) {
                        Tile(value: Show.number(t.days7), label: "Last 7 days")
                        Tile(value: Show.number(t.days30), label: "Last 30 days")
                        Tile(value: Show.number(t.year), label: "Last 12 months")
                    }
                    DayBars(points: (a.daily ?? []).map { DayBars.Point(date: $0.date, value: Double($0.downloads)) }, tint: Palette.store, unit: "Downloads")
                } header: { Text("All apps, downloads each day").font(.title3.bold()) }
                Section {
                    ForEach(a.apps ?? []) { app in
                        NavigationLink { AppDetailView(app: app) } label: {
                            HStack(spacing: 14) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(app.name).font(.title3.bold())
                                    Text("30 days \(Show.number(app.days30)) · 12 months \(Show.number(app.year))").font(.title3)
                                }
                                Spacer(minLength: 8)
                                Chart(app.daily) { d in
                                    BarMark(x: .value("Day", d.date, unit: .day), y: .value("Downloads", d.downloads))
                                        .foregroundStyle(Palette.store)
                                }
                                .chartXAxis(.hidden).chartYAxis(.hidden)
                                .frame(width: 110, height: 44)
                                .accessibilityHidden(true)
                            }
                            .padding(.vertical, 4)
                        }
                        .accessibilityIdentifier("app-\(app.id)")
                    }
                } header: { Text("Each app").font(.title3.bold()) }
                Section {
                    Text("First-time downloads, by Apple's day (Pacific time). Apple publishes each day the next morning; latest: \(Show.day(a.latestDay ?? "")).")
                        .font(.body).foregroundStyle(.secondary)
                }
            } else if let problem = store.appStoreProblem {
                Problem(text: problem)
            }
        }
        .navigationTitle("App Store")
    }
}

struct AppDetailView: View {
    let app: AppFigures
    @State private var year = false

    var body: some View {
        let countries = year ? app.countriesYear : app.countries30
        List {
            Section {
                HStack(alignment: .top) {
                    Tile(value: Show.number(app.latest), label: "Latest day")
                    Tile(value: Show.number(app.days7), label: "7 days")
                    Tile(value: Show.number(app.days30), label: "30 days")
                }
                DayBars(points: app.daily.map { DayBars.Point(date: $0.date, value: Double($0.downloads)) }, tint: Palette.store, unit: "Downloads")
                Row(label: "Last 12 months", value: Show.number(app.year))
                Row(label: "Updates, 30 days", value: Show.number(app.updates30))
            } header: { Text("Downloads each day").font(.title3.bold()) }
            Section {
                Picker("Period", selection: $year) {
                    Text("30 days").tag(false)
                    Text("12 months").tag(true)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("country-period")
                if countries.isEmpty {
                    Text("No downloads in this period.").font(.title3).foregroundStyle(.secondary)
                } else {
                    RankBars(items: countries.prefix(8).map { RankBars.Item(label: "\($0.flag) \($0.name)", value: Double($0.downloads)) }, tint: Palette.store)
                    ForEach(countries) { c in
                        Row(label: "\(c.flag) \(c.name)", value: Show.number(c.downloads))
                    }
                }
            } header: { Text("Countries").font(.title3.bold()) }
        }
        .navigationTitle(app.name)
    }
}

// MARK: - The Scorecard: last seen

struct LastSeenView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        List {
            if let p = store.people {
                Section {
                    HStack(alignment: .top) {
                        Tile(value: String(p.publicMembers), label: "Public group")
                        Tile(value: String(p.people), label: "All groups")
                    }
                    HStack(alignment: .top) {
                        Tile(value: String(p.seenToday), label: "Seen today", tint: Palette.scorecard)
                        Tile(value: String(p.seen7), label: "In 7 days")
                        Tile(value: String(p.notSeen), label: "Not seen yet")
                    }
                }
                Section {
                    ForEach(p.lastSeen) { person in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(person.name).font(.title3.bold())
                                Text(person.groups.joined(separator: ", ")).font(.body).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 12)
                            Text(Show.seen(person.lastSeen)).font(.title3).multilineTextAlignment(.trailing)
                        }
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)
                    }
                } header: { Text("Last seen").font(.title3.bold()) }
            } else if let problem = store.peopleProblem {
                Problem(text: problem)
            }
        }
        .navigationTitle("The Scorecard")
    }
}

// MARK: - Download-link clicks

struct DownloadsView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        List {
            if let d = store.downloads {
                Section {
                    HStack(alignment: .top) {
                        Tile(value: String(d.totals.today), label: "Today")
                        Tile(value: String(d.totals.yesterday), label: "Yesterday")
                        Tile(value: Show.number(d.totals.total), label: "All time")
                    }
                } header: { Text("All apps").font(.title3.bold()) }
                Section {
                    RankBars(items: d.apps.filter { $0.total > 0 }.sorted { $0.total > $1.total }
                        .map { RankBars.Item(label: $0.app, value: Double($0.total)) }, tint: Palette.clicks)
                } header: { Text("All time, by app").font(.title3.bold()) }
                Section {
                    ForEach(d.apps) { a in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.app).font(.title3.bold())
                            Text("Today \(a.today) · yesterday \(a.yesterday) · all time \(Show.number(a.total))").font(.title3)
                        }
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)
                    }
                } header: { Text("Each app").font(.title3.bold()) }
                Section {
                    Text("Download-link clicks on the Cuberoot site, not verified installs.").font(.body).foregroundStyle(.secondary)
                }
            } else if let problem = store.downloadsProblem {
                Problem(text: problem)
            }
        }
        .navigationTitle("Download clicks")
    }
}

// MARK: - The Marker

struct MarkerView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        List {
            if let m = store.marker {
                PeriodSection(title: "Today so far", p: m.today)
                PeriodSection(title: "Yesterday (\(Show.day(m.yesterday.day)))", p: m.yesterday)
                Section {
                    HStack(alignment: .top) {
                        Tile(value: Show.number(m.lifetime.setups), label: "Rounds")
                        Tile(value: Show.number(m.lifetime.cardsPosted), label: "Cards posted")
                    }
                    Row(label: "Signed in", value: Show.number(m.lifetime.signedIn))
                    Row(label: "Guests", value: Show.number(m.lifetime.guests))
                } header: { Text("Since \(Show.day(m.countedSince))").font(.title3.bold()) }
            } else if let problem = store.markerProblem {
                Problem(text: problem)
            }
        }
        .navigationTitle("The Marker")
    }
}

struct PeriodSection: View {
    let title: String
    let p: MarkerUsage.Period

    var body: some View {
        Section {
            HStack(alignment: .top) {
                Tile(value: String(p.setups), label: "Rounds", tint: Palette.marker)
                Tile(value: String(p.cardsPosted), label: "Cards posted")
            }
            Row(label: "Signed in", value: String(p.signedIn))
            Row(label: "Guests", value: String(p.guests))
            ForEach(p.courses) { c in
                Label(c.name, systemImage: "mappin.and.ellipse").font(.title3)
            }
        } header: { Text(title).font(.title3.bold()) }
    }
}
