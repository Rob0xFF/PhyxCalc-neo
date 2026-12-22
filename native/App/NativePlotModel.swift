import AppKit

// Plot coordinates are a display projection. The original decimal strings and
// complex components stay in each dataset; no result is fed back to the engine.
enum PlotAxisID: Int, CaseIterable {
    case bottom, top, left, right
    var horizontal: Bool { self == .bottom || self == .top }
    @MainActor var title: String {
        switch self {
        case .bottom: return L("X unten", "X bottom")
        case .top: return L("X oben", "X top")
        case .left: return L("Y links", "Y left")
        case .right: return L("Y rechts", "Y right")
        }
    }
}

struct PlotAxisOptions {
    var automatic = true
    var logarithmic = false
    var inverted = false
    var minimum = 0.0
    var maximum = 10.0
    var step = 0.0
    var titleEnabled = true
    var title = ""
}

struct PlotRange: Equatable {
    var lower: Double
    var upper: Double
}

struct PlotScale {
    let range: PlotRange
    let logarithmic: Bool
    let inverted: Bool
    let ticks: [Double]
    let minorTicks: [Double]
    private var low: Double { logarithmic ? log10(range.lower) : range.lower }
    private var high: Double { logarithmic ? log10(range.upper) : range.upper }

    func fraction(_ value: Double) -> Double? {
        guard value.isFinite, !logarithmic || value > 0 else { return nil }
        let value = logarithmic ? log10(value) : value
        let f = (value - low) / (high - low)
        guard f.isFinite else { return nil }
        return inverted ? 1 - f : f
    }
    func value(at fraction: Double) -> Double {
        let t = inverted ? 1 - fraction : fraction
        let value = low + t * (high - low)
        return logarithmic ? pow(10, value) : value
    }

    static func make(values: [Double], options: PlotAxisOptions, zoom: PlotRange? = nil) -> PlotScale? {
        let valid = values.filter { $0.isFinite && (!options.logarithmic || $0 > 0) }
        var low = zoom?.lower ?? (options.automatic ? valid.min() ?? (options.logarithmic ? 1 : 0) : options.minimum)
        var high = zoom?.upper ?? (options.automatic ? valid.max() ?? 10 : options.maximum)
        guard low.isFinite, high.isFinite, low <= high, !options.logarithmic || low > 0 else { return nil }
        if low == high {
            guard options.automatic && zoom == nil else { return nil }
            if options.logarithmic { low /= 10; high *= 10 }
            else { let pad = max(abs(low) * 0.05, 0.5); low -= pad; high += pad }
        }
        guard low.isFinite, high.isFinite, high > low else { return nil }
        let automatic = options.automatic && zoom == nil
        let lo = options.logarithmic ? log10(low) : low
        let hi = options.logarithmic ? log10(high) : high
        let span = hi - lo
        guard span.isFinite, span > 0 else { return nil }
        let manualStep = zoom == nil && !options.automatic ? options.step : 0
        let rough = span / 5
        let magnitude = pow(10, floor(log10(rough)))
        guard magnitude.isFinite, magnitude > 0 else { return nil }
        let step = manualStep > 0 ? manualStep : ([1.0, 2, 2.5, 5, 10].first { $0 * magnitude >= rough } ?? 10) * magnitude
        guard step.isFinite, step > 0 else { return nil }
        var lower = lo, upper = hi
        if automatic {
            lower = floor(lo / step) * step
            upper = ceil(hi / step) * step
            if options.logarithmic { lower = max(log10(Double.leastNonzeroMagnitude), lower); upper = min(log10(Double.greatestFiniteMagnitude), upper) }
        }
        guard lower.isFinite, upper.isFinite, upper > lower, (upper - lower).isFinite else { return nil }
        // A tiny explicit tick interval must not allocate unbounded arrays.
        let tickStep = step * max(1, ceil((upper - lower) / step / 150))
        let start = ceil(lower / tickStep) * tickStep
        guard start.isFinite else { return nil }
        let count = min(151, max(0, Int(min(151, ((upper - start) / tickStep).rounded(.down) + 1))))
        func convert(_ value: Double) -> Double { options.logarithmic ? pow(10, value) : (abs(value) < tickStep * 1e-10 ? 0 : value) }
        let ticks = (0..<count).map { convert(start + Double($0) * tickStep) }.filter { $0.isFinite && (!options.logarithmic || $0 > 0) }
        var minors: [Double] = []
        if options.logarithmic && tickStep >= 1 {
            let first = max(-323, Int(floor(lower))), last = min(308, Int(ceil(upper)))
            if last - first < 80 {
                for exponent in first...max(first, last) {
                    for multiple in 2...9 {
                        let value = Double(multiple) * pow(10, Double(exponent))
                        if value.isFinite, value > 0, log10(value) > lower, log10(value) < upper { minors.append(value) }
                    }
                }
            }
        } else {
            let small = tickStep / 5
            let begin = ceil(lower / small) * small
            if small > 0, begin.isFinite {
                for index in 0..<min(751, max(0, Int(min(751, ((upper - begin) / small).rounded(.down) + 1)))) {
                    let value = begin + Double(index) * small
                    if abs(value / tickStep - (value / tickStep).rounded()) > 1e-6 { minors.append(convert(value)) }
                }
            }
        }
        let finalLow = options.logarithmic ? (lower <= log10(Double.leastNonzeroMagnitude) ? Double.leastNonzeroMagnitude : pow(10, lower)) : lower
        let finalHigh = options.logarithmic ? (upper >= log10(Double.greatestFiniteMagnitude) ? Double.greatestFiniteMagnitude : pow(10, upper)) : upper
        guard finalLow.isFinite, finalHigh.isFinite, finalHigh > finalLow, !options.logarithmic || finalLow > 0 else { return nil }
        return PlotScale(range: PlotRange(lower: finalLow, upper: finalHigh), logarithmic: options.logarithmic,
                         inverted: options.inverted, ticks: ticks, minorTicks: minors)
    }
}

@MainActor
final class PlotCurve {
    let id = UUID()
    let raw: [String: Any]
    var name: String
    var visible = true
    var xAxis: PlotAxisID = .bottom
    var yAxis: PlotAxisID = .left
    var color: NSColor
    var lineStyle = 0 // solid, dashed, dotted, points only
    var symbol = 0
    var symbolSize = 5.0
    let points: [NSPoint]
    let units: [String]
    let hasOutOfRangeValues: Bool
    let logarithmic: Bool

    init(dataset: [String: Any], index: Int) {
        raw = dataset
        name = dataset["name"] as? String ?? "\(index + 1)"
        units = dataset["units"] as? [String] ?? []
        logarithmic = dataset["logarithmic"] as? Bool ?? false
        let colors: [NSColor] = [.systemBlue, .systemOrange, .systemGreen, .systemPink, .systemPurple, .systemTeal, .systemRed]
        color = colors[index % colors.count]
        var outside = false
        func coordinate(_ value: Any?) -> Double? {
            let raw = String(describing: value ?? "")
            guard let value = Double(raw), value.isFinite else { outside = true; return nil }
            let mantissa = raw.lowercased().split(separator: "e").first ?? ""
            if value == 0 && mantissa.contains(where: { "123456789".contains($0) }) { outside = true; return nil }
            return value
        }
        var parsed: [NSPoint] = []
        if let rows = dataset["points"] as? [[String: Any]] {
            for row in rows {
                if let x = coordinate(row["x"]), let y = coordinate(row["y"]) { parsed.append(NSPoint(x: x, y: y)) }
            }
        } else if let rows = dataset["data"] as? [[String]] {
            for row in rows where row.count >= 2 {
                if let x = coordinate(row[0]), let y = coordinate(row[1]) { parsed.append(NSPoint(x: x, y: y)) }
            }
        }
        points = outside ? [] : parsed
        hasOutOfRangeValues = outside
    }
}

struct PlotMarker {
    var visible = false
    var x = 0.0
    var y = 0.0
    var line = 3
    var symbol = 0
    var size = 7.0
}

struct PlotExportSize {
    var width = 1200.0
    var height = 800.0
    var dpiX = 144.0
    var dpiY = 144.0
    var millimeters: NSSize { NSSize(width: width / dpiX * 25.4, height: height / dpiY * 25.4) }
    var points: NSSize { NSSize(width: width / dpiX * 72, height: height / dpiY * 72) }
    mutating func setMillimeters(_ size: NSSize) { width = (size.width / 25.4 * dpiX).rounded(); height = (size.height / 25.4 * dpiY).rounded() }
    var valid: Bool {
        [width, height, dpiX, dpiY].allSatisfy { $0.isFinite && $0 >= 1 }
            && width <= 16384 && height <= 16384 && width * height <= 64_000_000
            && points.width.isFinite && points.height.isFinite && points.width > 0 && points.height > 0
            && points.width <= 16384 && points.height <= 16384
    }
}

@MainActor
final class NativePlotModel {
    var curves: [PlotCurve]
    var axes = Dictionary(uniqueKeysWithValues: PlotAxisID.allCases.map { ($0, PlotAxisOptions()) })
    var decimalSeparator = "."
    var titleEnabled = false
    var title = ""
    var legendEnabled = true
    var legendPosition = 2 // left, right, bottom, top
    var gridEnabled = true
    var majorX = true, majorY = true, minorX = false, minorY = false
    var lineWidth = 2.0
    var marker = PlotMarker()
    var exportSize = PlotExportSize()
    var colors: [String: NSColor] = [:]
    var zoom: [PlotAxisID: PlotRange] = [:]
    var zoomHistory: [[PlotAxisID: PlotRange]] = []
    var onChange: (() -> Void)?
    init(datasets: [[String: Any]] = [], decimalSeparator: String = ".") {
        curves = datasets.enumerated().map { PlotCurve(dataset: $0.element, index: $0.offset) }
        self.decimalSeparator = decimalSeparator
        if curves.contains(where: \.logarithmic) { axes[.bottom]?.logarithmic = true }
    }
    var visibleCurves: [PlotCurve] { curves.filter(\.visible) }
    var activeAxes: Set<PlotAxisID> { Set(visibleCurves.flatMap { [$0.xAxis, $0.yAxis] }) }
    func changed(resetZoom: Bool = false) {
        if resetZoom { zoom = [:]; zoomHistory = [] }
        onChange?()
    }
    func scale(_ id: PlotAxisID) -> PlotScale? {
        let values = visibleCurves.filter { id.horizontal ? $0.xAxis == id : $0.yAxis == id }
            .flatMap { curve in curve.points.map { id.horizontal ? Double($0.x) : Double($0.y) } }
        return PlotScale.make(values: values, options: axes[id]!, zoom: zoom[id])
    }
    func axisTitle(_ id: PlotAxisID) -> String {
        guard let options = axes[id], options.titleEnabled else { return "" }
        if !options.title.isEmpty { return options.title }
        let units = Set(visibleCurves.filter { id.horizontal ? $0.xAxis == id : $0.yAxis == id }.compactMap { curve -> String? in
            let index = id.horizontal ? 0 : 1
            return curve.units.count > index && !curve.units[index].isEmpty ? curve.units[index] : nil
        }).sorted()
        let name = id.horizontal ? "x" : "y"
        return units.isEmpty ? name : "\(name) [\(units.joined(separator: "; "))]"
    }
    func color(_ key: String) -> NSColor {
        if let custom = colors[key] { return custom }
        switch key {
        case "canvas", "background": return .textBackgroundColor
        case "grid": return .separatorColor
        case "minorGrid": return .separatorColor.withAlphaComponent(0.35)
        case "ticks": return .secondaryLabelColor
        default: return .labelColor
        }
    }
    func format(_ value: Double) -> String { String(format: "%.5g", value).replacingOccurrences(of: ".", with: decimalSeparator) }
    func editable(_ value: Double) -> String {
        // Swift's shortest round-trip representation preserves neighbouring
        // display coordinates without exposing binary tails for values like 0.1.
        var text=String(value)
        if text.hasSuffix(".0") { text.removeLast(2) }
        return text.replacingOccurrences(of:".",with:decimalSeparator)
    }
    func resetZoom() { zoom = [:]; zoomHistory = []; changed() }
    func zoomBack() { if let previous = zoomHistory.popLast() { zoom = previous; changed() } }
    func zoom(to selection: NSRect, in area: NSRect) {
        guard selection.width > 5, selection.height > 5 else { return }
        var next: [PlotAxisID: PlotRange] = [:]
        for id in activeAxes {
            guard let scale = scale(id) else { continue }
            let a = id.horizontal ? (selection.minX - area.minX) / area.width : (selection.minY - area.minY) / area.height
            let b = id.horizontal ? (selection.maxX - area.minX) / area.width : (selection.maxY - area.minY) / area.height
            let lower = scale.value(at: a), upper = scale.value(at: b)
            if lower.isFinite, upper.isFinite { next[id] = PlotRange(lower: min(lower, upper), upper: max(lower, upper)) }
        }
        if !next.isEmpty { zoomHistory.append(zoom); zoom = next; changed() }
    }
}
