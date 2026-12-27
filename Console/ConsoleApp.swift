// ConsoleApp.swift — Willy's console: Google usage, downloads, The Marker, The Scorecard.
// Screens only; every figure comes from The Marker's helper (owner only).
import SwiftUI

@main
struct ConsoleApp: App {
    @StateObject private var session = Session()
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
                .environmentObject(store)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    @AppStorage(TextSize.key) private var size = TextSize.large.rawValue   // A+ to start, like The Scorecard

    var body: some View {
        Group {
            if session.signedIn { OverviewView() } else { SignInView() }
        }
        .dynamicTypeSize((TextSize(rawValue: size) ?? .large).dynamic)
        .onChange(of: session.signedIn) { _, now in
            if now { Task { await store.refresh(session) } } else { store.clear() }
        }
        .onChange(of: phase) { _, now in
            if now == .active && session.signedIn { Task { await store.refresh(session) } }
        }
    }
}

// MARK: - Sign in

struct SignInView: View {
    @EnvironmentObject var session: Session
    @State private var email = ""
    @State private var password = ""
    @State private var problem = ""
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Console").font(.largeTitle.bold())
                Text("Sign in with your Scorecard owner email and password.")
                    .font(.title3)
                if !session.notice.isEmpty {
                    Text(session.notice).font(.title3.bold()).foregroundStyle(.red)
                        .accessibilityIdentifier("notice")
                }
                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.title3)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 12).stroke(.secondary))
                    .accessibilityIdentifier("email")
                SecureField("Password", text: $password)
                    .font(.title3)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 12).stroke(.secondary))
                    .accessibilityIdentifier("password")
                    .onSubmit { go() }
                if !problem.isEmpty {
                    Text(problem).font(.title3.bold()).foregroundStyle(.red)
                        .accessibilityIdentifier("problem")
                }
                Button(action: go) {
                    HStack {
                        Spacer()
                        if busy { ProgressView() } else { Text("Sign in").font(.title2.bold()) }
                        Spacer()
                    }
                    .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .disabled(busy)
                .accessibilityIdentifier("signin")
                Text("Version \(Config.version)").font(.body).foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
    }

    private func go() {
        guard !busy else { return }
        busy = true
        problem = ""
        Task {
            do { try await session.signIn(email: email, password: password); password = "" }
            catch { problem = (error as? LocalizedError)?.errorDescription ?? "Sign-in failed." }
            busy = false
        }
    }
}

// MARK: - First screen: one card per area, a tap opens its details

struct OverviewView: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var store: Store
    @State private var askSignOut = false
    @AppStorage(TextSize.key) private var size = TextSize.large.rawValue
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    LauncherRow()
                    let warnings = store.warnings
                    if !warnings.isEmpty {
                        Card(title: "Warnings", symbol: "exclamationmark.triangle.fill", tint: Palette.warn) {
                            ForEach(warnings, id: \.self) { w in
                                Text(w).font(.title3.weight(.semibold)).foregroundStyle(Palette.warn)
                            }
                        }
                        .accessibilityIdentifier("warnings")
                    }
                    if width == .regular {
                        // iPad / wide window: two cards side by side
                        // Willy, 4 Dec 2026: Google and Apple side by side at the top, then the
                        // services, then his apps in the lower section. Cards in a row are made the
                        // same height, so no gap is left under a shorter one.
                        Grid(horizontalSpacing: 18, verticalSpacing: 18) {
                            GridRow(alignment: .top) { cloudCard; appStoreCard }
                            GridRow(alignment: .top) { cloudflareCard; cronCard }
                            GridRow(alignment: .top) { scorecardCard; markerCard }
                            GridRow(alignment: .top) { clicksCard.gridCellColumns(2) }
                        }
                    } else {
                        VStack(spacing: 18) { cloudCard; appStoreCard; cloudflareCard; cronCard; scorecardCard; markerCard; clicksCard }
                    }
                    footer
                }
                .padding(18)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Console")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // One small button, like The Scorecard's: each tap goes A -> A+ -> A++ -> A
                    let now = TextSize(rawValue: size) ?? .large
                    Button { size = now.next.rawValue } label: {
                        Text(now.label).font(.system(size: 14, weight: .semibold)).frame(minWidth: 30)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .dynamicTypeSize(.large)
                    .accessibilityLabel("Text size \(now.label)")
                    .accessibilityIdentifier("text-size")
                }
            }
            // The refresh runs in its own task: pulling down must not cancel it half-way
            // (that showed "No connection" on every card, Willy 3 Dec 2026).
            .refreshable { await Task { await store.refresh(session) }.value }
            .alert("Sign out of Console?", isPresented: $askSignOut) {
                Button("Cancel", role: .cancel) {}
                Button("Sign out", role: .destructive) { session.signOut() }
            }
            .task { if store.updatedAt == nil { await store.refresh(session) } }
        }
    }

    // Google Cloud
    @ViewBuilder private var cloudCard: some View {
        let card = Card(title: "Google Cloud", symbol: "cloud.fill", tint: Palette.cloud, chevron: !store.cloud.isEmpty, note: store.notes["cloud"]) {
            if let problem = store.cloudProblem { Problem(text: problem) }
            else if store.cloud.isEmpty { Waiting() }
            else {
                HStack(alignment: .top) {
                    Tile(value: String(format: "%.2f h", store.monthHours), label: "Paid this month",
                         tint: store.monthHours >= 0.8 * Store.freeHoursMonth ? Palette.warn : .primary)
                    Tile(value: Show.hours(store.todayHours), label: "Today so far")
                }
                UsageBar(used: store.monthHours, limit: Store.freeHoursMonth, tint: Palette.cloud)
                Text(String(format: "%.0f%% of about %.0f free hours a month", 100 * store.monthHours / Store.freeHoursMonth, Store.freeHoursMonth))
                    .font(.subheadline).foregroundStyle(.secondary)
                    .accessibilityIdentifier("cloud-share")
                let hs = store.hoursSeries
                if !hs.points.isEmpty {
                    StackedDayBars(points: hs.points, order: hs.order, unit: "Paid hours", height: 120)
                }
            }
        }
        if store.cloud.isEmpty { card } else {
            NavigationLink { CloudView() } label: { card }.buttonStyle(.plain).accessibilityIdentifier("open-cloud")
        }
    }

    // Cloudflare (1.1.4): today's requests and AI allowance, against the free daily limits
    @ViewBuilder private var cloudflareCard: some View {
        let card = Card(title: "Cloudflare", symbol: "network", tint: Palette.marker, chevron: store.cloudflare != nil, note: store.notes["cloudflare"]) {
            if let problem = store.cloudflareProblem { Problem(text: problem) }
            else if let c = store.cloudflare {
                HStack(alignment: .top) {
                    Tile(value: Show.number(c.today.requests), label: "Requests today")
                    Tile(value: String(c.today.scans), label: "Scorecard scans today")
                }
                let rq = Double(c.today.requests) / Double(max(1, c.limits.requests))
                Text(String(format: "Requests: %.0f%% of %@ free a day", 100 * rq, Show.number(c.limits.requests)))
                    .font(.subheadline).foregroundStyle(.secondary)
                UsageBar(used: Double(c.today.requests), limit: Double(c.limits.requests), tint: Palette.marker)
                Text(String(format: "AI allowance: %@ of %@ neurons (%.0f%%)", Show.number(c.today.neurons), Show.number(c.limits.neurons),
                            100 * Double(c.today.neurons) / Double(max(1, c.limits.neurons))))
                    .font(.subheadline).foregroundStyle(.secondary)
                UsageBar(used: Double(c.today.neurons), limit: Double(c.limits.neurons), tint: Palette.clicks)
                if let r = Show.date(c.resetsAt) {
                    Text("Resets at \(Show.clock(r))").font(.subheadline).foregroundStyle(.secondary)
                }
                if let relay = c.relay { RelaySummary(relay: relay) }
            } else { Waiting() }
        }
        if store.cloudflare != nil { NavigationLink { CloudflareView() } label: { card }.buttonStyle(.plain).accessibilityIdentifier("open-cloudflare") }
        else { card }
    }

    // App Store
    @ViewBuilder private var appStoreCard: some View {
        let ready = store.appStore?.ready == true
        let card = Card(title: "App Store", symbol: "apple.logo", tint: Palette.store, chevron: ready, note: store.notes["appstore"]) {
            if let problem = store.appStoreProblem { Problem(text: problem) }
            else if let a = store.appStore {
                if let t = a.totals, ready {
                    HStack(alignment: .top) {
                        Tile(value: Show.number(t.latest), label: "Downloads \(Show.day(a.latestDay ?? ""))")
                        Tile(value: Show.number(t.days30), label: "Last 30 days")
                    }
                    let ds = store.downloadSeries
                    if !ds.points.isEmpty { StackedDayBars(points: ds.points, order: ds.order, unit: "Downloads", height: 120) }
                } else {
                    Text("Apple's figures are not in yet. They are read twice a day.").font(.title3).foregroundStyle(.secondary)
                }
            } else { Waiting() }
        }
        if ready { NavigationLink { AppStoreView() } label: { card }.buttonStyle(.plain).accessibilityIdentifier("open-appstore") }
        else { card }
    }

    // The Scorecard
    @ViewBuilder private var scorecardCard: some View {
        let card = Card(title: "The Scorecard", symbol: "figure.golf", tint: Palette.scorecard, chevron: store.people != nil, note: store.notes["people"]) {
            if let problem = store.peopleProblem { Problem(text: problem) }
            else if let p = store.people {
                HStack(alignment: .top) {
                    Tile(value: String(p.publicMembers), label: "Public group members").accessibilityIdentifier("public-members")
                    Tile(value: String(p.seenToday), label: "Seen today")
                }
                Text("Tap for the last-seen list").font(.body).foregroundStyle(.secondary)
            } else { Waiting() }
        }
        if store.people != nil { NavigationLink { LastSeenView() } label: { card }.buttonStyle(.plain).accessibilityIdentifier("open-lastseen") }
        else { card }
    }

    // Download-link clicks on the Cuberoot site
    @ViewBuilder private var clicksCard: some View {
        let card = Card(title: "Download clicks", symbol: "arrow.down.circle.fill", tint: Palette.clicks, chevron: store.downloads != nil, note: store.notes["downloads"]) {
            if let problem = store.downloadsProblem { Problem(text: problem) }
            else if let d = store.downloads {
                HStack(alignment: .top) {
                    Tile(value: String(d.totals.today), label: "Today")
                    Tile(value: String(d.totals.yesterday), label: "Yesterday")
                }
                Text("On the Cuberoot site").font(.body).foregroundStyle(.secondary)
            } else { Waiting() }
        }
        if store.downloads != nil { NavigationLink { DownloadsView() } label: { card }.buttonStyle(.plain).accessibilityIdentifier("open-downloads") }
        else { card }
    }

    // The Marker
    @ViewBuilder private var markerCard: some View {
        let card = Card(title: "The Marker", symbol: "flag.fill", tint: Palette.marker, chevron: store.marker != nil, note: store.notes["marker"]) {
            if let problem = store.markerProblem { Problem(text: problem) }
            else if let m = store.marker {
                HStack(alignment: .top) {
                    Tile(value: String(m.today.setups), label: "Rounds today")
                    Tile(value: String(m.yesterday.setups), label: "Yesterday")
                }
                Text("\(m.today.cardsPosted) cards posted today").font(.body).foregroundStyle(.secondary)
            } else { Waiting() }
        }
        if store.marker != nil { NavigationLink { MarkerView() } label: { card }.buttonStyle(.plain).accessibilityIdentifier("open-marker") }
        else { card }
    }

    // Scheduled jobs on cron-job.org (1.1.5): how many are on, how many fail; failing ones by name
    @ViewBuilder private var cronCard: some View {
        let card = Card(title: "Scheduled jobs", symbol: "clock.fill", tint: Palette.cloud, chevron: store.cronJobs != nil, note: store.notes["cronjobs"]) {
            if let problem = store.cronJobsProblem { Problem(text: problem) }
            else if let c = store.cronJobs {
                HStack(alignment: .top) {
                    Tile(value: String(c.on), label: "Jobs switched on")
                    Tile(value: String(c.failing), label: "Failing now", tint: c.failing > 0 ? Palette.warn : .primary)
                }
                // Like cron-job.org's own list (1.1.6): the 3 most recent runs (a failing job always
                // first), then "N more…"; tapping the card shows every job.
                let on = c.jobs.filter { $0.on }
                let recent = on.sorted { a, b in
                    if (a.ok == false) != (b.ok == false) { return a.ok == false }
                    return (Show.date(a.lastRun) ?? .distantPast) > (Show.date(b.lastRun) ?? .distantPast)
                }
                let shown = Array(recent.prefix(max(3, on.filter { $0.ok == false }.count)))
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(shown) { j in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: j.ok == false ? "xmark.octagon.fill" : j.ok == true ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(j.ok == false ? Palette.warn : j.ok == true ? Color.green : Color.secondary)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(j.title).font(.subheadline.weight(.semibold))
                                    .foregroundStyle(j.ok == false ? Palette.warn : Color.primary)
                                Text(CronLine.result(j) + (CronLine.when(j.nextRun).map { " · next \($0)" } ?? ""))
                                    .font(.footnote).foregroundStyle(j.ok == false ? Palette.warn : Color.secondary)
                            }
                        }
                    }
                }
                if on.count > shown.count {
                    Text("\(on.count - shown.count) more…").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.cloud)
                        .accessibilityIdentifier("cron-more")
                }
            } else { Waiting() }
        }
        if store.cronJobs != nil { NavigationLink { CronJobsView() } label: { card }.buttonStyle(.plain).accessibilityIdentifier("open-cronjobs") }
        else { card }
    }

    @AppStorage(LauncherRow.hiddenKey) private var launcherHidden = false

    private var footer: some View {
        VStack(spacing: 12) {
            if store.loading {
                Label("Updating…", systemImage: "arrow.triangle.2.circlepath").font(.title3).foregroundStyle(.secondary)
            } else if let at = store.updatedAt {
                Text("Updated \(Show.clock(at)) · pull down to update").font(.title3).foregroundStyle(.secondary)
            }
            if launcherHidden, store.launcher?.show == true {
                Button { launcherHidden = false } label: {
                    Text("Show app launcher").font(.title3.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("launcher-show")
            }
            Button(role: .destructive) { askSignOut = true } label: {
                Text("Sign out").font(.title3.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 10)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("signout")
            Text("Version \(Config.version)").font(.body).foregroundStyle(.secondary)
        }
        .padding(.top, 6)
    }
}
