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
}

/// A rounded card with a coloured title line.
struct Card<Content: View>: View {
    let title: String
    let symbol: String
    let tint: Color
    var chevron = false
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
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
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
            Text(value).font(.title.weight(.bold)).foregroundStyle(tint).minimumScaleFactor(0.6).lineLimit(1)
            Text(label).font(.body).foregroundStyle(.secondary).lineLimit(2)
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
            AxisMarks(values: .stride(by: .day, count: max(1, points.count / 4))) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.abbreviated).day(), centered: false)
                    .font(.footnote.weight(.semibold))
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { _ in
                AxisGridLine()
                AxisValueLabel().font(.footnote.weight(.semibold))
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

/// Horizontal bars for a ranked list (countries, apps).
struct RankBars: View {
    struct Item: Identifiable { let label: String; let value: Double; var id: String { label } }
    let items: [Item]
    let tint: Color

    var body: some View {
        Chart(items) { i in
            BarMark(x: .value("Count", i.value), y: .value("Name", i.label))
                .foregroundStyle(tint.gradient)
                .cornerRadius(3)
                .annotation(position: .trailing) {
                    Text(Show.number(Int(i.value))).font(.footnote.weight(.bold))
                }
        }
        .chartXAxis(.hidden)
        .chartYAxis { AxisMarks { _ in AxisValueLabel().font(.body.weight(.semibold)) } }
        .frame(height: CGFloat(max(1, items.count)) * 44 + 10)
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
