import Foundation

@main
@MainActor
struct NeoModelHost {
    static func main() async {
        var checks = 0, failures = 0
        let directory = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : NSTemporaryDirectory())
            .appendingPathComponent("neo-host-\(UUID().uuidString)")
        do {
            try await NeoSharedChecks.run(directory: directory) { success, message in
                checks += 1
                if !success { failures += 1; print("FAIL: \(message)") }
            }
        } catch { failures += 1; print("ERROR: \(error)") }
        #if NEO_PLOT_HOST_TEST
        let plot = NeoPlotModelChecks.run()
        checks += plot.checks; failures += plot.failures.count
        plot.failures.forEach { print("FAIL: \($0)") }
        print("Plot projection and editor ranges: \(plot.checks) checks; \(plot.failures.count) failures")
        #endif
        print("Shared Foundation model on macOS: \(checks) checks; \(failures) failures")
        print("Artifacts: \(directory.path)")
        if failures > 0 { exit(1) }
    }
}
