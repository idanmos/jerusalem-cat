import Foundation
import Observation
import QuartzCore

/// Counts pictures, and writes the same numbers as the button that copies the speed in the web game, so that the two can be compared.
@MainActor @Observable
final class Pace {
    private(set) var line = ""
    private(set) var report = ""
    @ObservationIgnored private var times: [Double] = []
    @ObservationIgnored private var all: [Double] = []
    @ObservationIgnored private var loading = 0.0
    @ObservationIgnored private var link: CADisplayLink?

    func loaded(in seconds: Double) {
        loading = seconds
        #if !os(macOS)
        let link = CADisplayLink(target: self, selector: #selector(refresh)) // asks a ProMotion screen for its full pace
        let most = Float(Machine.pictures)
        link.preferredFrameRateRange = CAFrameRateRange(minimum: min(60, most), maximum: most, preferred: most)
        link.add(to: .main, forMode: .common)
        self.link = link
        #endif
    }
    @objc private func refresh() {}

    /// A screen at rest (the map untouched, a menu) asks for few pictures: the city model at the full
    /// ProMotion pace cost 122% of a processor on Idan's phone. Anything moving asks for the full pace again.
    func rest(_ on: Bool) {
        #if !os(macOS)
        guard let link else { return }
        if on {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 10, maximum: 30, preferred: 15)
        } else {
            let most = Float(Machine.pictures)
            link.preferredFrameRateRange = CAFrameRateRange(minimum: min(60, most), maximum: most, preferred: most)
        }
        #endif
    }

    /// how long a part of the loading took: the last ones go into the report
    func mark(_ name: String, since: Date) { marks[name] = Date().timeIntervalSince(since) }
    @ObservationIgnored private var marks: [String: Double] = [:]

    func tick(_ dt: Double) {
        guard dt > 0 else { return }
        times.append(dt)
        if all.count < 60_000 { all.append(dt) }
        guard times.reduce(0, +) > 0.5 else { return }
        let fps = Double(times.count) / times.reduce(0, +), slow = 1000 * (times.max() ?? 0)
        line = String(localized: "\(Int(fps.rounded())) pictures a second · slowest \(Int(slow.rounded())) ms")
        times.removeAll(keepingCapacity: true)
    }

    func makeReport() -> String {
        let sorted = all.sorted(), n = sorted.count
        guard n > 0 else { return "" }
        let mean = Double(n) / all.reduce(0, +), slow = sorted.suffix(max(1, n / 100)), low = Double(slow.count) / slow.reduce(0, +), missed = all.filter { $0 > 1.5 / mean }.count
        let heat = ["cool", "getting warm", "warm", "very warm"][min(3, ProcessInfo.processInfo.thermalState.rawValue)]
        report = String(format: "Native, %@\nLoading %.1f s (%@)\nAverage %.1f pictures a second, the slowest hundredth %.1f, stalls %d of %d\nMemory %.0f MB, heat: %@, screen up to %d",
                        Machine.name, loading, marks.sorted { $0.key < $1.key }.map { String(format: "%@ %.2f", $0.key, $0.value) }.joined(separator: ", "), mean, low, missed, n, Pace.memory, heat, Machine.pictures)
        return report
    }

    // Ten seconds of play to a line, and where the slowest picture was. At a pause they go into the app's own cache and nowhere else; tools/pace.sh fetches them over the cable.
    @ObservationIgnored private var lines: [String] = []
    @ObservationIgnored private var span = (time: 0.0, count: 0, late: 0, work: 0.0, slow: 0.0, at: V3.zero, main: 0.0, all: 0.0)
    /// Unclamped scene update intervals for the current ten seconds of exploration.
    @ObservationIgnored private var intervals: [Double] = []

    /// Summarizes one window using nearest ranks in milliseconds.
    /// - Parameter samples: Positive scene intervals in seconds.
    /// - Returns: Private timing diagnostics for the installed build.
    private static func timing(_ samples: [Double]) -> String {
        let sorted = samples.sorted()
        let count = sorted.count
        guard count > 0 else { return "" }
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        return String(format: "build %@, n %d, p50 %.2f p95 %.2f p99 %.2f ms, >16.7 %d >33.3 %d",
                      build, count, sorted[(count - 1) / 2] * 1000,
                      sorted[(95 * count - 1) / 100] * 1000, sorted[(99 * count - 1) / 100] * 1000,
                      sorted.filter { $0 > 0.0167 }.count, sorted.filter { $0 > 0.0333 }.count)
    }

    /// Records one exploration update before simulation time is capped.
    /// - Parameters:
    ///   - dt: Scene interval in seconds.
    ///   - work: Update work in seconds.
    ///   - p: Cat position in metres.
    func note(_ dt: Double, work: Double, at p: V3) {
        guard dt.isFinite, dt > 0 else { return }
        intervals.append(dt)
        func busy(_ clock: clockid_t) -> Double { var t = timespec(); clock_gettime(clock, &t); return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9 }
        if span.count == 0 { (span.main, span.all) = (busy(CLOCK_THREAD_CPUTIME_ID), busy(CLOCK_PROCESS_CPUTIME_ID)) }
        span.time += dt; span.count += 1; span.work += work
        if dt > 1.25 / 60 { span.late += 1 }
        if dt > span.slow { (span.slow, span.at) = (dt, p) }
        guard span.time > 10 else { return }
        let n = Double(span.count), ms = 1000 / n
        lines.append(String(format: "%.0f a second, %.0f %% late, own work %.1f ms, main thread %.1f, all threads %.1f, slowest %.0f ms at %.0f %.0f %.0f, heat %d, sharp %.2f", n / span.time, 100 * Double(span.late) / n, ms * span.work,
                            ms * (busy(CLOCK_THREAD_CPUTIME_ID) - span.main), ms * (busy(CLOCK_PROCESS_CPUTIME_ID) - span.all), 1000 * span.slow, span.at.x, span.at.y, span.at.z, ProcessInfo.processInfo.thermalState.rawValue, Machine.sharp) + ", " + Self.timing(intervals))
        intervals.removeAll(keepingCapacity: true)
        span = (0, 0, 0, 0, 0, .zero, 0, 0)
    }
    func keep() {
        guard !lines.isEmpty, let file = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appending(path: "pace.txt") else { return }
        let old = (try? String(contentsOf: file, encoding: .utf8))?.split(separator: "\n").suffix(400).map(String.init) ?? []
        try? (old + ["\(Date.now.formatted(.iso8601)) \(Machine.name)"] + lines).joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
        lines = []
    }

    private static var memory: Double {
        var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return ok == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }
}
