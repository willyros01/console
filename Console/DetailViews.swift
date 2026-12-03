// DetailViews.swift — the screens one tap below the first screen.
import SwiftUI

// MARK: - Google Cloud: all projects, then one project

struct CloudView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        List {
            Section {
                Row(label: "This month, all projects", value: Show.hours(store.monthHours))
                Row(label: "Free, about", value: String(format: "%.0f h a month", Store.freeHoursMonth))
            }
            Section {
                ForEach(store.cloud) { p in
                    if let u = p.usage {
                        NavigationLink { ProjectView(name: p.project.name, usage: u) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(p.project.name).font(.title3.bold())
                                Text("Month \(Show.hours(u.month.hours)) · today \(Show.hours(u.today.hours))")
                                    .font(.title3)
                                    .foregroundStyle(u.warnings.isEmpty ? Color.primary : Color.red)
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
                    ForEach(usage.warnings, id: \.self) { Text($0).font(.title3.bold()).foregroundStyle(.red) }
                }
            }
            DaySection(title: "Today so far", day: usage.today)
            DaySection(title: "Yesterday (\(Show.day(usage.yesterday.day)))", day: usage.yesterday)
            Section {
                Row(label: "Paid hours", value: Show.hours(usage.month.hours))
                ForEach(usage.month.functions) { f in
                    Row(label: f.name, value: "\(Show.number(f.runs)) runs · \(Show.hours(f.hours))")
                }
            } header: { Text("This month").font(.title3.bold()) }
            Section {
                ForEach(usage.perDay.reversed()) { d in
                    Row(label: Show.day(d.day) + (d.soFar == true ? " (so far)" : ""), value: Show.hours(d.hours))
                }
            } header: { Text("Paid hours each day").font(.title3.bold()) }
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
            if day.functions.isEmpty {
                Text("No functions ran.").font(.title3).foregroundStyle(.secondary)
            }
            ForEach(day.functions) { f in
                Row(label: f.name, value: "\(Show.number(f.runs)) runs · \(Show.hours(f.hours))")
            }
            Row(label: "Database reads", value: Show.number(day.db.reads))
            Row(label: "Database writes", value: Show.number(day.db.writes))
            Row(label: "Database deletes", value: Show.number(day.db.deletes))
        } header: { Text(title).font(.title3.bold()) }
    }
}

// MARK: - The Scorecard: last seen

struct LastSeenView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        List {
            if let p = store.people {
                Section {
                    Row(label: "Public group members", value: String(p.publicMembers))
                    Row(label: "People, all groups", value: String(p.people))
                    Row(label: "Seen today", value: String(p.seenToday))
                    Row(label: "Seen in 7 days", value: String(p.seen7))
                    Row(label: "Not seen yet", value: String(p.notSeen))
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
        .navigationTitle("Last seen")
    }
}

// MARK: - Downloads

struct DownloadsView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        List {
            if let d = store.downloads {
                Section {
                    Row(label: "Today", value: String(d.totals.today))
                    Row(label: "Yesterday (\(Show.day(d.yesterday)))", value: String(d.totals.yesterday))
                    Row(label: "All time", value: Show.number(d.totals.total))
                } header: { Text("All apps").font(.title3.bold()) }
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
                    Text("Download-link clicks, not verified installs.").font(.body).foregroundStyle(.secondary)
                }
            } else if let problem = store.downloadsProblem {
                Problem(text: problem)
            }
        }
        .navigationTitle("Downloads")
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
                    Row(label: "Rounds", value: Show.number(m.lifetime.setups))
                    Row(label: "Signed in", value: Show.number(m.lifetime.signedIn))
                    Row(label: "Guests", value: Show.number(m.lifetime.guests))
                    Row(label: "Cards posted", value: Show.number(m.lifetime.cardsPosted))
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
            Row(label: "Rounds", value: String(p.setups))
            Row(label: "Signed in", value: String(p.signedIn))
            Row(label: "Guests", value: String(p.guests))
            Row(label: "Cards posted", value: String(p.cardsPosted))
            ForEach(p.courses) { c in
                Text(c.name).font(.title3)
            }
        } header: { Text(title).font(.title3.bold()) }
    }
}
