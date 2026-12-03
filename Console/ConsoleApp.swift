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
                .dynamicTypeSize(.xxLarge ... .accessibility3)   // large text always (Willy's eyes)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if session.signedIn { OverviewView() } else { SignInView() }
        }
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
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.title3)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 12).stroke(.secondary))
                    .accessibilityIdentifier("email")
                SecureField("Password", text: $password)
                    .textContentType(.password)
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

// MARK: - First screen

struct OverviewView: View {
    @EnvironmentObject var session: Session
    @EnvironmentObject var store: Store
    @State private var askSignOut = false

    var body: some View {
        NavigationStack {
            List {
                let warnings = store.warnings
                if !warnings.isEmpty {
                    Section {
                        ForEach(warnings, id: \.self) { w in
                            Text(w).font(.title3.bold()).foregroundStyle(.red)
                        }
                    } header: { Text("Warnings").font(.title3.bold()) }
                    .accessibilityIdentifier("warnings")
                }

                Section {
                    if let problem = store.cloudProblem {
                        Problem(text: problem)
                    } else if store.cloud.isEmpty {
                        Waiting()
                    } else {
                        NavigationLink { CloudView() } label: {
                            Row(label: "Paid hours this month",
                                value: String(format: "%.2f of about %.0f", store.monthHours, Store.freeHoursMonth))
                        }
                        .accessibilityIdentifier("open-cloud")
                        Row(label: "Today so far", value: Show.hours(store.todayHours))
                        Row(label: "Yesterday", value: Show.hours(store.yesterdayHours))
                    }
                } header: { Text("Google Cloud").font(.title3.bold()) }

                Section {
                    if let problem = store.peopleProblem {
                        Problem(text: problem)
                    } else if let p = store.people {
                        Row(label: "Public group members", value: String(p.publicMembers))
                            .accessibilityIdentifier("public-members")
                        NavigationLink { LastSeenView() } label: {
                            Row(label: "Last seen", value: "\(p.seenToday) today")
                        }
                        .accessibilityIdentifier("open-lastseen")
                    } else { Waiting() }
                } header: { Text("The Scorecard").font(.title3.bold()) }

                Section {
                    if let problem = store.downloadsProblem {
                        Problem(text: problem)
                    } else if let d = store.downloads {
                        NavigationLink { DownloadsView() } label: {
                            Row(label: "Clicks today", value: String(d.totals.today))
                        }
                        .accessibilityIdentifier("open-downloads")
                        Row(label: "Yesterday", value: String(d.totals.yesterday))
                    } else { Waiting() }
                } header: { Text("Downloads").font(.title3.bold()) }

                Section {
                    if let problem = store.markerProblem {
                        Problem(text: problem)
                    } else if let m = store.marker {
                        NavigationLink { MarkerView() } label: {
                            Row(label: "Rounds today", value: String(m.today.setups))
                        }
                        .accessibilityIdentifier("open-marker")
                        Row(label: "Yesterday", value: String(m.yesterday.setups))
                    } else { Waiting() }
                } header: { Text("The Marker").font(.title3.bold()) }

                Section {
                    if store.loading {
                        Text("Updating…").font(.title3).foregroundStyle(.secondary)
                    } else if let at = store.updatedAt {
                        Text("Updated \(Show.clock(at)). Pull down to update.").font(.title3).foregroundStyle(.secondary)
                    }
                    Button("Sign out") { askSignOut = true }
                        .font(.title3)
                        .accessibilityIdentifier("signout")
                    Text("Version \(Config.version)").font(.body).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Console")
            .refreshable { await store.refresh(session) }
            .confirmationDialog("Sign out of Console?", isPresented: $askSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) { session.signOut() }
                Button("Cancel", role: .cancel) {}
            }
            .task { if store.updatedAt == nil { await store.refresh(session) } }
        }
    }
}

// MARK: - Pieces

struct Row: View {
    let label: String
    let value: String
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.title3)
            Spacer(minLength: 12)
            Text(value).font(.title3.bold()).multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

struct Problem: View {
    let text: String
    var body: some View { Text(text).font(.title3).foregroundStyle(.red) }
}

struct Waiting: View {
    var body: some View {
        HStack { ProgressView(); Text("Loading…").font(.title3).foregroundStyle(.secondary) }
    }
}
