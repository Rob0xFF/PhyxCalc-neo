// Independent native presentation-model checks. Compile together with
// native/App/NativePlotModel.swift; the calculator engine is not linked.
import AppKit

@MainActor
func L(_ german: String, _ english: String) -> String { german }

@MainActor
enum NativePlotModelChecks {
    static func run(check: (Bool, String) -> Void) {
        func near(_ actual: Double?, _ expected: Double, _ tolerance: Double = 1e-11) -> Bool {
            guard let actual else { return false }
            return abs(actual - expected) <= tolerance * max(1, abs(expected))
        }
        var axis = PlotAxisOptions()
        let zero = PlotScale.make(values: [0, 0], options: axis)
        check(zero != nil && zero!.range.lower < 0 && zero!.range.upper > 0, "constant-zero automatic range has nonzero extent")
        let ordinary = PlotScale.make(values: [-3, 7], options: axis)
        check(ordinary != nil && ordinary!.range.lower <= -3 && ordinary!.range.upper >= 7, "automatic bounds enclose every point")
        axis.step = 1000
        let staleManualStep = PlotScale.make(values: [-3, 7], options: axis)
        check(staleManualStep?.range == ordinary?.range && staleManualStep?.ticks == ordinary?.ticks,
              "automatic scale ignores a previously configured manual step")

        axis.automatic = false; axis.minimum = -2; axis.maximum = 8; axis.step = 2
        let linear = PlotScale.make(values: [], options: axis)
        check(linear?.ticks == [-2, 0, 2, 4, 6, 8], "explicit linear ticks")
        check(near(linear?.fraction(-2), 0) && near(linear?.fraction(8), 1), "linear coordinate endpoints")
        check(near(linear?.value(at: 0.25), 0.5), "linear coordinate interpolation")
        axis.inverted = true
        let inverted = PlotScale.make(values: [], options: axis)
        check(near(inverted?.fraction(-2), 1) && near(inverted?.fraction(8), 0), "inverted coordinate endpoints")
        check(near(inverted?.value(at: 0.25), 5.5), "inverted coordinate interpolation")
        check(inverted?.fraction(.infinity) == nil && inverted?.fraction(.nan) == nil, "reject nonfinite coordinates")

        axis.inverted = false; axis.logarithmic = true
        axis.minimum = 1; axis.maximum = 1000; axis.step = 1
        let logarithmic = PlotScale.make(values: [], options: axis)
        check(logarithmic?.ticks == [1, 10, 100, 1000], "log tick step is measured in decades")
        check(near(logarithmic?.fraction(10), 1.0 / 3.0), "log coordinate mapping")
        check(near(logarithmic?.value(at: 0.5), sqrt(1000)), "log interpolation is geometric")
        check(logarithmic?.fraction(0) == nil && logarithmic?.fraction(-1) == nil, "nonpositive values cannot enter a logarithmic axis")
        axis.minimum = 0
        check(PlotScale.make(values: [], options: axis) == nil, "log manual minimum must be positive")
        axis.minimum = 10; axis.maximum = 1
        check(PlotScale.make(values: [], options: axis) == nil, "reversed manual bounds are rejected")
        axis.minimum = 1; axis.maximum = 1
        check(PlotScale.make(values: [], options: axis) == nil, "equal manual bounds do not silently change into another range")
        axis.logarithmic = false; axis.minimum = .nan; axis.maximum = 1
        check(PlotScale.make(values: [], options: axis) == nil, "NaN manual bound is rejected before tick integer conversion")
        axis.minimum = 0; axis.maximum = .infinity
        check(PlotScale.make(values: [], options: axis) == nil, "infinite manual bound is rejected")
        axis.minimum = -Double.greatestFiniteMagnitude; axis.maximum = Double.greatestFiniteMagnitude
        check(PlotScale.make(values: [], options: axis) == nil, "overflowing axis span returns an explicit invalid scale")
        axis.logarithmic = false; axis.minimum = 0; axis.maximum = 1; axis.step = 1e-100
        let dense = PlotScale.make(values: [], options: axis)
        check(dense != nil && dense!.ticks.count <= 151 && dense!.minorTicks.count <= 751, "tiny explicit step has bounded tick storage")
        axis = PlotAxisOptions(); axis.logarithmic = true
        let tiny = PlotScale.make(values: [Double.leastNonzeroMagnitude, 1e-320], options: axis)
        check(tiny != nil && tiny!.range.lower <= Double.leastNonzeroMagnitude && tiny!.range.upper >= 1e-320,
              "log auto bounds retain the smallest representable positive coordinate")

        let original: [String: Any] = ["name": "curve", "units": ["m", "s"], "logarithmic": false,
            "data": [["0", "0"], ["100", "100"]],
            "columns": [[ ["real": "9007199254740993", "imag": "1e-400"] ]]]
        let originalBytes = try! JSONSerialization.data(withJSONObject: original, options: [.sortedKeys])
        let model = NativePlotModel(datasets: [original,
            ["name": "second", "units": ["K", "A"], "data": [["100", "1000"], ["200", "2000"]]]])
        model.curves[1].xAxis = .top; model.curves[1].yAxis = .right
        check(model.activeAxes == Set(PlotAxisID.allCases), "independent dataset axes activate all four sides")
        check(model.axisTitle(.bottom) == "x [m]" && model.axisTitle(.top) == "x [K]", "unit titles follow assigned horizontal axis")
        check(model.axisTitle(.left) == "y [s]" && model.axisTitle(.right) == "y [A]", "unit titles follow assigned vertical axis")
        model.axes[.top]?.title = "Time"
        check(model.axisTitle(.top) == "Time", "custom title replaces derived title")
        model.axes[.top]?.titleEnabled = false
        check(model.axisTitle(.top).isEmpty, "axis title can be hidden")
        model.axes[.bottom]?.inverted = true
        model.zoom(to: NSRect(x: 10, y: 50, width: 20, height: 100), in: NSRect(x: 0, y: 0, width: 100, height: 200))
        check(near(model.zoom[.bottom]?.lower, 70) && near(model.zoom[.bottom]?.upper, 90), "zoom respects inverted bottom axis")
        check(near(model.zoom[.left]?.lower, 25) && near(model.zoom[.left]?.upper, 75), "zoom maps left axis independently")
        check(near(model.zoom[.top]?.lower, 110) && near(model.zoom[.top]?.upper, 130), "zoom maps independent top scale")
        check(near(model.zoom[.right]?.lower, 1250) && near(model.zoom[.right]?.upper, 1750), "zoom maps independent right scale")
        model.zoomBack()
        check(model.zoom.isEmpty && model.zoomHistory.isEmpty, "zoom back restores original ranges")
        model.zoom(to: NSRect(x: 10, y: 50, width: 20, height: 100), in: NSRect(x: 0, y: 0, width: 100, height: 200))
        model.resetZoom()
        check(model.zoom.isEmpty && model.zoomHistory.isEmpty, "reset clears zoom and history")
        model.curves[0].name = "renamed"; model.curves[0].visible = false
        check(model.activeAxes == Set([.top, .right]), "hiding dataset disables its unused axes")
        let retainedBytes = try! JSONSerialization.data(withJSONObject: model.curves[0].raw, options: [.sortedKeys])
        check(retainedBytes == originalBytes, "presentation edits preserve all exact raw and complex dataset values")
        model.decimalSeparator = ","
        check(model.format(1.25) == "1,25", "axis labels honor decimal comma")

        let overflowing = PlotCurve(dataset: ["data": [["1", "2"], ["1e400", "3"]]], index: 0)
        check(overflowing.hasOutOfRangeValues && overflowing.points.isEmpty, "overflow rejects complete curve instead of plotting a false partial curve")
        let underflowing = PlotCurve(dataset: ["data": [["1e-400", "2"]]], index: 0)
        check(underflowing.hasOutOfRangeValues && underflowing.points.isEmpty, "nonzero underflow does not turn into a plotted zero")
        let zeros = PlotCurve(dataset: ["data": [["-0", "0e-400"]]], index: 0)
        check(!zeros.hasOutOfRangeValues && zeros.points.count == 1, "genuine zeros remain valid coordinates")
        let logModel = NativePlotModel(datasets: [["logarithmic": true, "data": [["1", "2"], ["10", "3"]]]])
        check(logModel.axes[.bottom]?.logarithmic == true, "datalog initializes a logarithmic x axis")

        var export = PlotExportSize()
        export.width = 600; export.height = 300; export.dpiX = 300; export.dpiY = 150
        check(near(export.millimeters.width, 50.8) && near(export.millimeters.height, 50.8), "separate horizontal and vertical DPI produce correct millimeters")
        check(near(export.points.width, 144) && near(export.points.height, 144), "PDF physical size uses each corresponding DPI")
        export.setMillimeters(NSSize(width: 25.4, height: 50.8))
        check(export.width == 300 && export.height == 300, "millimeter-to-pixel conversion uses DPI-Y for height")
        export.width = 300; export.height = 200; export.dpiX = 96; export.dpiY = 96
        check(export.valid, "original 300x200px export remains supported")
        export.width = 1200; export.height = 800; export.dpiX = 600; export.dpiY = 600
        check(export.valid, "small high-resolution print export remains supported")
        export.dpiY = 0
        check(!export.valid, "zero DPI is rejected")
        export.dpiY = 600; export.width = .infinity
        check(!export.valid, "nonfinite export size is rejected")
        export.width = 16384; export.height = 16384
        check(!export.valid, "oversized image allocation is bounded")
    }
}

@main
@MainActor
struct PlotModelTestMain {
    static func main() {
        var checks = 0, failures = 0
        NativePlotModelChecks.run { success, message in
            checks += 1
            if !success { failures += 1; print("FAIL: \(message)") }
        }
        print("Independent plot model: \(checks) checks; \(failures) failures")
        if failures > 0 { exit(1) }
    }
}
