import Foundation
import SwiftUI

enum NeoPlotModelChecks {
    static func run() -> (checks: Int, failures: [String]) {
        var count = 0
        var failures: [String] = []
        func check(_ condition: Bool, _ message: String) { count += 1; if !condition { failures.append(message) } }
        let raw: [String: Any] = ["name": "Exact", "points": [["x": "9007199254740993", "y": "1,0"], ["x": "2", "y": "3"]]]
        let projected = NeoPlotSeries.from(raw)
        check(projected.hasOutOfRangeValues && projected.points.isEmpty, "invalid/noncanonical coordinate never silently becomes zero")
        check((raw["points"] as? [[String: String]])?.first?["x"] == "9007199254740993", "rendering leaves original decimal strings untouched")
        let huge = NeoPlotSeries.from(["points": [["x": "1e400", "y": "1"]]])
        check(huge.hasOutOfRangeValues && huge.points.isEmpty, "overflow is not plotted as a misleading finite value")
        let tiny = NeoPlotSeries.from(["points": [["x": "1e-400", "y": "1"]]])
        check(tiny.hasOutOfRangeValues && tiny.points.isEmpty, "nonzero underflow is not plotted as zero")
        let zero = NeoPlotSeries.from(["points": [["x": "0e-400", "y": "1"]]])
        check(!zero.hasOutOfRangeValues && zero.points.first?.x == 0, "exact zero remains valid")
        let log = NeoPlotScale.make([0.1, 1, 10, 100], logarithmic: true, inverted: false)!
        check(abs((log.fraction(1) ?? -1) - 1.0 / 3) < 1e-12, "logarithmic coordinates")
        check(log.fraction(0) == nil && log.fraction(-1) == nil, "logarithmic scale excludes nonpositive points")
        check(abs(log.value(at: log.fraction(10)!) - 10) < 1e-10, "logarithmic coordinate roundtrip")
        let inverse = NeoPlotScale.make([0.1, 1, 10, 100], logarithmic: true, inverted: true)!
        check(abs((inverse.fraction(1) ?? -1) - 2.0 / 3) < 1e-12, "inverted logarithmic coordinates")
        check(NeoPlotScale.make([-1, 0], logarithmic: true, inverted: false) == nil, "all-invalid logarithmic dataset")
        check(NeoPlotScale.make([], logarithmic: false, inverted: false, limits: 1...10) != nil, "explicit finite range")
        let constant = NeoPlotScale.make([5, 5], logarithmic: false, inverted: false)!
        check(constant.lower < 5 && constant.upper > 5, "constant data receives a nonzero span")
        check(log.ticks.count <= 12 && log.ticks.allSatisfy(\.isFinite), "bounded finite tick generation")
        check(NeoPlotScale.make([-1e308, 1e308], logarithmic: false, inverted: false) == nil, "overflowing span is rejected")
        let source = "// 😀\r\n2+3\n=5"
        let range = (source as NSString).range(of: "2+3")
        check(NeoEditorRange.currentLine(in: source, selection: NSRange(location: range.location + 1, length: 0)) == range, "current line uses UTF-16 after emoji/CRLF")
        check(NeoEditorRange.bounded(NSRange(location: NSNotFound, length: 99), in: "😀") == NSRange(location: 2, length: 0), "out-of-bounds cursor clamps in UTF-16")
        let original = [NeoPlotSeries(name: "same name", points: [CGPoint(x: 0, y: 1)]),
                        NeoPlotSeries(name: "same name", points: [CGPoint(x: 0, y: 2)], color: .green)]
        var customized = original
        customized[0].color = .red; customized[0].visible = false; customized[0].lineStyle = 2
        customized[0].xAxis = .top; customized[0].yAxis = .right
        customized[1].color = .purple; customized[1].lineStyle = 3
        let refreshed = [NeoPlotSeries(name: "same name", points: [CGPoint(x: 0, y: 1)]),
                         NeoPlotSeries(name: "same name", points: [CGPoint(x: 0, y: 2)], color: .green)]
        let added = NeoPlotSeries(name: "new curve", points: [CGPoint(x: 3, y: 4)], color: .orange)
        let merged = NeoPlotSeries.merging(refreshed + [added], previousSource: original.map(\.source), displayed: customized)
        check(merged.count == 3, "new dataset appends to the visible plot")
        check(merged[0].id == original[0].id && merged[1].id == original[1].id, "fresh source UUIDs retain existing view identities")
        check(merged[0].color == .red && !merged[0].visible && merged[0].lineStyle == 2, "append preserves color, visibility and line style")
        check(merged[0].xAxis == .top && merged[0].yAxis == .right, "append preserves four-axis assignment")
        check(merged[1].color == .purple && merged[1].lineStyle == 3, "duplicate expression names retain independent options by index")
        check(merged[2].id == added.id && merged[2].color == .orange && merged[2].visible, "new series receives its own presentation defaults")
        let changed = NeoPlotSeries(name: "same name", points: [CGPoint(x: 99, y: 2)])
        let replaced = NeoPlotSeries.merging([changed], previousSource: original.map(\.source), displayed: customized)
        check(replaced[0].id == changed.id && replaced[0].visible, "replacement data does not inherit an unrelated series identity")
        let shortened = NeoPlotSeries.merging([refreshed[0]], previousSource: original.map(\.source), displayed: customized)
        check(shortened.count == 1 && shortened[0].color == .red, "source removal keeps remaining matching presentation")
        return (count, failures)
    }
}
