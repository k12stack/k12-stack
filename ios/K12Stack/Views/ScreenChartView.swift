import Charts
import K12StackCore
import SwiftUI

/// The chart on a screen the server describes: the same figures the website draws (app/shared-screen.js, chart and timeline).
/// Every figure is also in the sections under it, so the chart is a picture of them and never the only place a figure is.
struct ScreenChartView: View {
    let chart: GovernanceScreens.Chart

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !chart.title.isEmpty { Text(chart.title).font(.subheadline).fontWeight(.semibold) }
            if chart.isTimeline {
                ScreenTimeline(chart: chart)
            } else {
                figures
            }
        }
        .padding(.vertical, 4)
    }

    private struct Point: Identifiable {
        let id: String
        let series: String
        let x: String
        let value: Double
        let quiet: Bool
    }

    private var points: [Point] {
        var made: [Point] = []
        for series in chart.series {
            for (index, value) in series.values.enumerated() where index < chart.x.count {
                guard let value else { continue }
                made.append(Point(id: "\(series.name)-\(index)", series: series.name, x: chart.x[index], value: value, quiet: series.quiet))
            }
        }
        return made
    }

    private var figures: some View {
        Chart(points) { point in
            if chart.isBars {
                BarMark(x: .value("When", point.x), y: .value("Amount", point.value))
                    .foregroundStyle(by: .value("What", point.series))
                    .position(by: .value("What", point.series))
            } else {
                LineMark(x: .value("When", point.x), y: .value("Amount", point.value), series: .value("What", point.series))
                    .foregroundStyle(by: .value("What", point.series))
                    .lineStyle(StrokeStyle(lineWidth: point.quiet ? 1.5 : 2, dash: point.quiet ? [3, 4] : []))
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let number = value.as(Double.self) { Text(short(number)) }
                }
            }
        }
        .chartLegend(chart.series.count > 1 ? .visible : .hidden)
        .frame(height: 200)
        .accessibilityLabel(chart.title)
    }

    private func short(_ number: Double) -> String {
        let size = abs(number)
        let sign = number < 0 ? "-" : ""
        let mark = chart.isMoney ? "$" : ""
        func words(_ x: Double, _ unit: String) -> String {
            "\(sign)\(mark)\(x.formatted(.number.precision(.fractionLength(x < 100 ? 0...1 : 0...0))))\(unit)"
        }
        if size >= 1_000_000_000 { return words(size / 1_000_000_000, "B") }
        if size >= 1_000_000 { return words(size / 1_000_000, "M") }
        if size >= 10_000 { return words(size / 1000, "K") }
        return words(size, "")
    }
}

/// Work over time: a bar from start to finish filled by how much is done, a dot for a single day, and a line where it first was.
private struct ScreenTimeline: View {
    let chart: GovernanceScreens.Chart

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(chart.bars) { bar in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(GovernanceScreens.plain(bar.label)).font(.footnote).lineLimit(2)
                        if bar.tone == .bad { Text("Late").font(.footnote).fontWeight(.semibold).foregroundStyle(Color.red) }
                        Spacer(minLength: 8)
                        Text(day(bar.to)).font(.footnote).foregroundStyle(.secondary)
                    }
                    GeometryReader { geo in
                        let width = geo.size.width
                        let start = chart.place(bar.from) * width
                        let end = max(chart.place(bar.to) * width, start + 3)
                        ZStack(alignment: .topLeading) {
                            Capsule().fill(Color.secondary.opacity(0.12)).frame(width: width, height: 8)
                            if bar.isPoint {
                                Circle().fill(color(bar.tone)).frame(width: 10, height: 10).offset(x: min(max(end - 5, 0), width - 10), y: -1)
                            } else {
                                Capsule().fill(color(bar.tone).opacity(0.35)).frame(width: end - start, height: 8).offset(x: start)
                                Capsule().fill(color(bar.tone)).frame(width: (end - start) * bar.done, height: 8).offset(x: start)
                            }
                            if let was = bar.was, was != bar.to {
                                Rectangle().fill(Color.primary.opacity(0.6)).frame(width: 2, height: 14).offset(x: chart.place(was) * width - 1, y: -3)
                            }
                            if let today = chart.today, let from = chart.from, let to = chart.to, today >= from, today <= to {
                                Rectangle().fill(Color.accentColor).frame(width: 1, height: 14).offset(x: chart.place(today) * width, y: -3)
                            }
                        }
                    }
                    .frame(height: 10)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(words(bar))
            }
            Text("The thin line is today. The dark line is the day it was first set for.").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func color(_ tone: GovernanceScreens.Tone) -> Color {
        switch tone {
        case .bad: return .red
        case .warn: return .orange
        default: return .accentColor
        }
    }

    private func day(_ date: Date) -> String {
        var style = Date.FormatStyle.dateTime.month(.abbreviated).day().year()
        style.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return date.formatted(style)
    }

    private func words(_ bar: GovernanceScreens.Chart.Bar) -> String {
        var said = bar.isPoint || bar.from == bar.to ? "\(bar.label), \(day(bar.to))" : "\(bar.label), \(day(bar.from)) to \(day(bar.to)), \(Int((bar.done * 100).rounded())) percent done"
        if let was = bar.was, was != bar.to { said += ", first set for \(day(was))" }
        if bar.tone == .bad { said += ", late" }
        return said
    }
}
