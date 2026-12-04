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
                let hs = store.hoursSeries
                if !hs.points.isEmpty { StackedDayBars(points: hs.points, order: hs.order, unit: "Paid hours") }
            } header: { Text("Paid hours each day").font(.title3.bold()) }
            if let t = store.hoursTable {
                Section {
                    DayTableView(table: t, decimals: 2, totalLabel: "Month", warnAbove: 1.0)
                } header: { Text("Day by day").font(.headline) } footer: {
                    Text("Red: a day over 1 paid hour.").font(.footnote)
                }
            }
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
                        Tile(value: Show.number(t.days30), label: "Last 30 days")
                        Tile(value: Show.number(t.year), label: "Last 12 months")
                    }
                    let ds = store.downloadSeries
                    if !ds.points.isEmpty { StackedDayBars(points: ds.points, order: ds.order, unit: "Downloads") }
                } header: { Text("All apps, downloads each day").font(.title3.bold()) }
                if let dt = store.downloadsTable {
                    Section {
                        DayTableView(table: dt, decimals: 0, totalLabel: "30 days")
                    } header: { Text("Day by day (days with downloads)").font(.headline) }
                }
                Section {
                    ForEach(a.apps ?? []) { app in
                        NavigationLink { AppDetailView(app: app) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(app.name).font(.headline)
                                Text("30 days \(Show.number(app.days30)) · 12 months \(Show.number(app.year))").font(.subheadline).foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                        .accessibilityIdentifier("app-\(app.id)")
                    }
                } header: { Text("Each app").font(.title3.bold()) }
                Section {
                    Text("First-time downloads, by Apple's day (Pacific time). Apple publishes each day the next morning; latest: \(Show.day(a.latestDay ?? "")).")
                        .font(.footnote).foregroundStyle(.secondary)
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
                    Tile(value: Show.number(app.days30), label: "Last 30 days")
                }
                HStack(alignment: .top) {
                    Tile(value: Show.number(app.year), label: "Last 12 months")
                    Tile(value: Show.number(app.updates30), label: "Updates, 30 days")
                }
            }
            Section {
                DayBars(points: app.daily.map { DayBars.Point(date: $0.date, value: Double($0.downloads)) }, tint: Palette.store, unit: "Downloads")
            } header: { Text("Downloads each day").font(.headline) }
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
                    ColourList(items: countries.map { ColourList.Item(label: "\($0.flag) \($0.name)", value: $0.downloads) })
                }
            } header: { Text("Countries").font(.headline) }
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
                    }
                    Tile(value: String(p.notSeen), label: "Not seen yet")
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
                    }
                    Tile(value: Show.number(d.totals.total), label: "All time")
                } header: { Text("All apps").font(.headline) }
                Section {
                    ColourList(items: d.apps.sorted { $0.total > $1.total }
                        .map { ColourList.Item(label: $0.app, value: $0.total, detail: "Today \($0.today) · yesterday \($0.yesterday)") })
                } header: { Text("Each app, all time").font(.headline) }
                Section {
                    Text("Download-link clicks on the Cuberoot site, not verified installs.").font(.footnote).foregroundStyle(.secondary)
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
