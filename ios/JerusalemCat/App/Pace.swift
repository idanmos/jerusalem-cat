import Foundation
import Observation
import QuartzCore
import UIKit

/// Counts pictures, and writes the same numbers as "העתקת נתוני מהירות" in the web game, so that the two can be compared.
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
        let link = CADisplayLink(target: self, selector: #selector(refresh)) // asks a ProMotion screen for its full pace
        let most = Float(UIScreen.main.maximumFramesPerSecond)
        link.preferredFrameRateRange = CAFrameRateRange(minimum: min(60, most), maximum: most, preferred: most)
        link.add(to: .main, forMode: .common)
        self.link = link
    }
    @objc private func refresh() {}

    /// how long a part of the loading took: the last ones go into the report
    func mark(_ name: String, since: Date) { marks[name] = Date().timeIntervalSince(since) }
    @ObservationIgnored private var marks: [String: Double] = [:]

    func tick(_ dt: Double) {
        guard dt > 0 else { return }
        times.append(dt)
        if all.count < 60_000 { all.append(dt) }
        guard times.reduce(0, +) > 0.5 else { return }
        let fps = Double(times.count) / times.reduce(0, +), slow = 1000 * (times.max() ?? 0)
        line = String(format: "%.0f תמונות בשנייה · האיטית %.0f אלפיות", fps, slow)
        times.removeAll(keepingCapacity: true)
    }

    func makeReport() -> String {
        let sorted = all.sorted(), n = sorted.count
        guard n > 0 else { return "" }
        let mean = Double(n) / all.reduce(0, +), slow = sorted.suffix(max(1, n / 100)), low = Double(slow.count) / slow.reduce(0, +), missed = all.filter { $0 > 1.5 / mean }.count
        let heat = ["רגיל", "מתחמם", "חם", "חם מאוד"][min(3, ProcessInfo.processInfo.thermalState.rawValue)]
        report = String(format: "נייטיב, %@, iOS %@\nטעינה %.1f שניות (%@)\nממוצע %.1f תמונות בשנייה, האחוז האיטי %.1f, קפיצות %d מתוך %d\nזיכרון %.0f מ״ב, חום: %@, מסך עד %d",
                        UIDevice.current.model, UIDevice.current.systemVersion, loading, marks.sorted { $0.key < $1.key }.map { String(format: "%@ %.2f", $0.key, $0.value) }.joined(separator: ", "), mean, low, missed, n, Pace.memory, heat, UIScreen.main.maximumFramesPerSecond)
        return report
    }

    private static var memory: Double {
        var info = task_vm_info_data_t(), count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let ok = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return ok == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }
}
