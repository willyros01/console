// Components.swift — the building blocks of every screen: cards, big-number tiles, charts.
import SwiftUI
import Charts

enum Palette {
    static let cloud = Color(red: 0.16, green: 0.45, blue: 0.85)
    static let store = Color(red: 0.10, green: 0.60, blue: 0.95)
    static let scorecard = Color(red: 0.13, green: 0.60, blue: 0.36)
    static let clicks = Color(red: 0.55, green: 0.36, blue: 0.85)
    static let marker = Color(red: 0.93, green: 0.55, blue: 0.13)
    static let warn = Color(red: 0.86, green: 0.20, blue: 0.18)
    /// A colour for each app, project or country (1.1.2), different in hue and lightness.
    static let series: [Color] = [
        Color(red: 0.22, green: 0.54, blue: 0.87), Color(red: 0.11, green: 0.62, blue: 0.46),
        Color(red: 0.85, green: 0.35, blue: 0.19), Color(red: 0.50, green: 0.47, blue: 0.87),
        Color(red: 0.83, green: 0.33, blue: 0.49), Color(red: 0.94, green: 0.62, blue: 0.15),
        Color(red: 0.39, green: 0.60, blue: 0.13), Color(red: 0.10, green: 0.70, blue: 0.80),
        Color(red: 0.60, green: 0.40, blue: 0.25), Color(red: 0.55, green: 0.55, blue: 0.58),
    ]
    static func colour(_ i: Int) -> Color { series[i % series.count] }
}

/// The text size, chosen with one small button like The Scorecard's: A, A+, A++ (1.1.2).
enum TextSize: Int, CaseIterable {
    case normal = 0, large = 1, huge = 2
    var label: String { ["A", "A+", "A++"][rawValue] }
    var dynamic: DynamicTypeSize { [.large, .xLarge, .xxxLarge][rawValue] }
    var next: TextSize { TextSize(rawValue: (rawValue + 1) % 3) ?? .large }
    static let key = "textSize"
}

/// A rounded card with a coloured title line.
struct Card<Content: View>: View {
    let title: String
    let symbol: String
    let tint: Color
    var chevron = false
    var note: String? = nil          // the helper's own line for this card (1.1.5)
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: symbol).font(.title3.weight(.semibold)).foregroundStyle(tint)
                Text(title).font(.title3.weight(.bold))
                Spacer()
                if chevron { Image(systemName: "chevron.right").font(.body.weight(.semibold)).foregroundStyle(.tertiary) }
            }
            content
            if let note {
                Text(note).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("note-\(title)")
            }
        }
        .padding(18)
        // Fill the row's height on the iPad (both cards in a row the same height: no gap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// One big number with its label under it.
struct Tile: View {
    let value: String
    let label: String
    var tint: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title2.weight(.bold)).foregroundStyle(tint).minimumScaleFactor(0.5).lineLimit(1)
            Text(label).font(.subheadline).foregroundStyle(.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Bars per day (downloads, paid hours ...). Big axis labels.
struct DayBars: View {
    struct Point: Identifiable { let date: Date; let value: Double; var id: Date { date } }
    let points: [Point]
    let tint: Color
    let unit: String
    var height: CGFloat = 170

    var body: some View {
        Chart(points) { p in
            BarMark(x: .value("Day", p.date, unit: .day), y: .value(unit, p.value))
                .foregroundStyle(tint.gradient)
                .cornerRadius(3)
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day(), centered: false)
                    .font(.caption.weight(.semibold))
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine()
                AxisValueLabel().font(.caption.weight(.semibold))
            }
        }
        .frame(height: height)
        .accessibilityLabel("\(unit) per day")
    }
}

/// A thin bar showing how much of a limit is used.
struct UsageBar: View {
    let used: Double
    let limit: Double
    let tint: Color

    var body: some View {
        let share = limit > 0 ? min(1, used / limit) : 0
        let colour = share >= 0.8 ? Palette.warn : tint
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(uiColor: .tertiarySystemFill))
                Capsule().fill(colour.gradient).frame(width: max(8, g.size.width * share))
            }
        }
        .frame(height: 14)
        .accessibilityLabel(String(format: "%.0f percent used", share * 100))
    }
}

/// Bars per day, one colour per app or project, stacked, with a key underneath (1.1.2).
struct StackedDayBars: View {
    struct Point: Identifiable { let date: Date; let series: String; let value: Double; var id: String { "\(series)|\(date.timeIntervalSince1970)" } }
    let points: [Point]
    let order: [String]          // series names, in colour order
    let unit: String
    var height: CGFloat = 150

    var body: some View {
        Chart(points) { p in
            BarMark(x: .value("Day", p.date, unit: .day), y: .value(unit, p.value))
                .foregroundStyle(by: .value("Name", p.series))
        }
        .chartForegroundStyleScale(domain: order, range: order.indices.map { Palette.colour($0) })
        .chartLegend(position: .bottom, alignment: .leading, spacing: 8) {
            FlowKey(names: order)
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day(), centered: false).font(.caption.weight(.semibold))
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine()
                AxisValueLabel().font(.caption.weight(.semibold))
            }
        }
        .frame(height: height + CGFloat((order.count + 1) / 2) * 22)
        .accessibilityLabel("\(unit) per day")
    }
}

/// The colour key: two names to a line, so it never runs off the screen.
struct FlowKey: View {
    let names: [String]
    var body: some View {
        let cols = [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)]
        LazyVGrid(columns: cols, alignment: .leading, spacing: 4) {
            ForEach(Array(names.enumerated()), id: \.offset) { i, n in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2).fill(Palette.colour(i)).frame(width: 10, height: 10)
                    Text(n).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}

/// A ranked list: name and number on one line, a coloured bar under it (1.1.2:
/// replaces the chart with names over the bars and the second, text-only list).
struct ColourList: View {
    struct Item: Identifiable { let label: String; let value: Int; var detail: String? = nil; var id: String { label } }
    let items: [Item]

    var body: some View {
        let top = max(1, items.map(\.value).max() ?? 1)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(item.label).font(.body)
                        Spacer(minLength: 8)
                        Text(Show.number(item.value)).font(.body.weight(.bold))
                    }
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(uiColor: .tertiarySystemFill))
                            Capsule().fill(Palette.colour(i))
                                .frame(width: item.value > 0 ? max(8, g.size.width * CGFloat(item.value) / CGFloat(top)) : 0)
                        }
                    }
                    .frame(height: 8)
                    if let d = item.detail { Text(d).font(.subheadline).foregroundStyle(.secondary) }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 4)
    }
}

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
    var body: some View {
        Label { Text(text).font(.title3) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
            .foregroundStyle(Palette.warn)
    }
}

struct Waiting: View {
    var body: some View {
        HStack(spacing: 10) { ProgressView(); Text("Loading…").font(.title3).foregroundStyle(.secondary) }
    }
}

/// A day-by-day table with totals (1.1.3): Day, a column per project or app, Total.
/// Long names get short column titles, with a key underneath.
struct DayTableView: View {
    let table: DayTable
    let decimals: Int               // 2 for hours, 0 for downloads
    let totalLabel: String          // "Month", "30 days"
    var warnAbove: Double? = nil    // a day total above this shows in red

    private func short(_ name: String) -> String {
        var n = name.components(separatedBy: ":").first ?? name
        if n.hasPrefix("The ") { n = String(n.dropFirst(4)) }
        return n.count <= 7 ? n : String(n.prefix(3))
    }
    private func num(_ x: Double) -> String { String(format: "%.\(decimals)f", x) }

    /// One cell. Styling goes on the cells, never on a GridRow (that would break the columns).
    private func cell(_ t: String, bold: Bool = false, dim: Bool = false, red: Bool = false) -> some View {
        Text(t)
            .font(bold ? .subheadline.monospacedDigit().weight(.bold) : .subheadline.monospacedDigit())
            .foregroundStyle(red ? Palette.warn : (dim ? Color.secondary : Color.primary))
    }

    var body: some View {
        let names = table.columns.map(short)
        let many = table.columns.count > 1
        VStack(alignment: .leading, spacing: 8) {
            Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 8) {
                GridRow {
                    cell("Day", bold: true, dim: true).gridColumnAlignment(.leading)
                    ForEach(Array(names.enumerated()), id: \.offset) { _, n in cell(n, bold: true, dim: true) }
                    if many { cell("Total", bold: true, dim: true) }
                }
                Divider()
                ForEach(table.rows) { r in
                    let hot = warnAbove.map { r.total > $0 } ?? false
                    GridRow {
                        cell(r.label, red: hot).gridColumnAlignment(.leading)
                        ForEach(Array(r.cells.enumerated()), id: \.offset) { _, v in cell(num(v), red: hot) }
                        if many { cell(num(r.total), bold: true, red: hot) }
                    }
                }
                Divider()
                GridRow {
                    cell(totalLabel, bold: true).gridColumnAlignment(.leading)
                    ForEach(Array(table.totals.enumerated()), id: \.offset) { _, v in cell(num(v), bold: true) }
                    if many { cell(num(table.grandTotal), bold: true) }
                }
            }
            let keyed = zip(names, table.columns).filter { $0.0.count < $0.1.count && $0.0 != $0.1.replacingOccurrences(of: "The ", with: "") }
            if !keyed.isEmpty {
                Text(keyed.map { "\($0.0) = \($0.1)" }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("day-table")
    }
}

/// The row of app icons at the top of the first screen (1.1.7). Tap an icon: that app
/// opens. The small x hides the row; "Show app launcher" at the bottom brings it back.
struct LauncherRow: View {
    static let hiddenKey = "launcherHidden"
    @EnvironmentObject var store: Store
    @Environment(\.openURL) private var openURL
    @AppStorage(LauncherRow.hiddenKey) private var hidden = false
    @State private var opened: String?          // simulator tests only: which address a tap chose
    @State private var couldNotOpen: String?

    private static let underTest = ProcessInfo.processInfo.arguments.contains("-uitest-mock")

    var body: some View {
        if let l = store.launcher, l.show, !l.apps.isEmpty, !hidden {
            VStack(alignment: .trailing, spacing: 4) {
                HStack(alignment: .top) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(l.apps) { a in
                                Button { open(a) } label: {
                                    VStack(spacing: 5) {
                                        AsyncImage(url: URL(string: a.icon)) { img in img.resizable().scaledToFill() }
                                            placeholder: { RoundedRectangle(cornerRadius: 12).fill(Color(uiColor: .tertiarySystemFill)) }
                                            .frame(width: 54, height: 54)
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        Text(a.name).font(.footnote).foregroundStyle(.primary).lineLimit(1)
                                    }
                                    .frame(minWidth: 60)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("launch-\(a.name)")
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    Button { hidden = true } label: {
                        Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Hide the app launcher")
                    .accessibilityIdentifier("launcher-hide")
                }
                if let o = opened { Text("Opened: \(o)").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("launcher-opened") }
                if let n = couldNotOpen {
                    Text("\(n) could not be opened from here on this device.").font(.subheadline).foregroundStyle(Palette.warn)
                        .accessibilityIdentifier("launcher-failed")
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
            // Keep each icon and the x findable on their own (the row's name must not cover them)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("launcher")
        }
    }

    /// 1.1.9 (Willy, 5 Dec 2026): an app with an app ID is opened by that ID; if that
    /// fails and it has an address, the address is the backup. Web apps open by address.
    /// What each icon does is set in the helper's list, never in this code.
    private func open(_ a: Launcher.App) {
        couldNotOpen = nil; opened = nil
        if let id = a.app, !id.isEmpty, AppOpener.open(bundleID: id) { return }
        guard !a.open.isEmpty, let url = URL(string: a.open) else { couldNotOpen = a.name; return }
        if Self.underTest { opened = a.open; return }      // the tests check the address chosen
        openURL(url) { ok in if !ok { couldNotOpen = a.name } }
    }
}

/// Opens an installed app by its app ID (1.1.8, Willy 5 Dec 2026), for apps that have no
/// web address of their own (The Marker, ATE). It uses iOS's own app-opening function,
/// which Apple does not document for apps; fine for this Ad Hoc console, which never goes
/// through the App Store. If iOS refuses, the row says so plainly.
enum AppOpener {
    static func open(bundleID: String) -> Bool {
        #if targetEnvironment(macCatalyst)
        return openOnMac(bundleID)
        #else
        return openOnIPhoneOrIPad(bundleID)
        #endif
    }

    /// The Mac's own, documented way (NSWorkspace): find the installed app by its ID, open it.
    private static func openOnMac(_ bundleID: String) -> Bool {
        guard let cls = NSClassFromString("NSWorkspace") as? NSObject.Type else { return false }
        let shared = NSSelectorFromString("sharedWorkspace")
        guard cls.responds(to: shared), let ws = cls.perform(shared)?.takeUnretainedValue() as? NSObject else { return false }
        let find = NSSelectorFromString("URLForApplicationWithBundleIdentifier:")
        guard ws.responds(to: find), let appURL = ws.perform(find, with: bundleID)?.takeUnretainedValue() as? NSURL else { return false }
        let openSel = NSSelectorFromString("openURL:")
        guard ws.responds(to: openSel) else { return false }
        typealias Fn = @convention(c) (AnyObject, Selector, NSURL) -> Bool
        guard unsafeBitCast(ws.method(for: openSel), to: Fn.self)(ws, openSel, appURL) else { return false }
        bringToFront(bundleID, triesLeft: 15)
        return true
    }

    /// Newer macOS may start the app behind the Console. Hand the front over to it and bring it
    /// forward (NSRunningApplication), checking every 0.2 s for up to 3 s while it starts.
    private static func bringToFront(_ bundleID: String, triesLeft: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            guard let runCls = NSClassFromString("NSRunningApplication") as? NSObject.Type else { return }
            let list = NSSelectorFromString("runningApplicationsWithBundleIdentifier:")
            let apps = (runCls.responds(to: list) ? runCls.perform(list, with: bundleID)?.takeUnretainedValue() as? [NSObject] : nil) ?? []
            guard let target = apps.first else {
                if triesLeft > 0 { bringToFront(bundleID, triesLeft: triesLeft - 1) }
                return
            }
            if let appCls = NSClassFromString("NSApplication") as? NSObject.Type {
                let sharedSel = NSSelectorFromString("sharedApplication")
                let yield = NSSelectorFromString("yieldActivationToApplication:")
                if appCls.responds(to: sharedSel), let nsApp = appCls.perform(sharedSel)?.takeUnretainedValue() as? NSObject,
                   nsApp.responds(to: yield) {
                    _ = nsApp.perform(yield, with: target)
                }
            }
            let activate = NSSelectorFromString("activateWithOptions:")
            if target.responds(to: activate) {
                typealias Act = @convention(c) (AnyObject, Selector, UInt) -> Bool
                _ = unsafeBitCast(target.method(for: activate), to: Act.self)(target, activate, 1) // all windows
            }
        }
    }

    private static func openOnIPhoneOrIPad(_ bundleID: String) -> Bool {
        guard let cls = NSClassFromString("LSApplicationWorkspace") as? NSObject.Type else { return false }
        let get = NSSelectorFromString("defaultWorkspace")
        guard cls.responds(to: get), let ws = cls.perform(get)?.takeUnretainedValue() as? NSObject else { return false }
        let sel = NSSelectorFromString("openApplicationWithBundleID:")
        guard ws.responds(to: sel) else { return false }
        typealias Fn = @convention(c) (AnyObject, Selector, NSString) -> Bool
        let fn = unsafeBitCast(ws.method(for: sel), to: Fn.self)
        return fn(ws, sel, bundleID as NSString)
    }
}
