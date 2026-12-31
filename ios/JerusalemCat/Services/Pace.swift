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

    private static var memory: Double {
        var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return ok == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }
}
