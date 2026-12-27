import Foundation
import os

#if canImport(MetricKit)
import MetricKit
#endif

/// Lightweight, on-device crash/hang diagnostics powered by Apple MetricKit.
/// Payloads stay on-device (and in the user's Apple Organizer if they opted in);
/// nothing is uploaded to third parties and no tracking identifiers are collected.
@MainActor
final class DiagnosticsMonitor: NSObject {
    static let shared = DiagnosticsMonitor()

    private let logger = Logger(subsystem: "com.everfolkstudio.infiltrado", category: "Diagnostics")
    private var isStarted = false

    private override init() {
        super.init()
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        #if canImport(MetricKit)
        MXMetricManager.shared.add(self)
        logger.info("MetricKit diagnostics monitor started")
        #else
        logger.info("MetricKit unavailable on this platform; diagnostics monitor idle")
        #endif
    }
}

#if canImport(MetricKit)
extension DiagnosticsMonitor: MXMetricManagerSubscriber {
    nonisolated func didReceive(_ payloads: [MXMetricPayload]) {
        let count = payloads.count
        DiagnosticsLog.write("MetricKit received \(count) metric payload(s)")
    }

    nonisolated func didReceive(_ payloads: [MXDiagnosticPayload]) {
        let count = payloads.count
        let crashes = payloads.reduce(0) { $0 + ($1.crashDiagnostics?.count ?? 0) }
        let hangs = payloads.reduce(0) { $0 + ($1.hangDiagnostics?.count ?? 0) }
        DiagnosticsLog.write("MetricKit received \(count) diagnostic payload(s): crashes=\(crashes) hangs=\(hangs)")
    }
}

/// Nonisolated logging helper so MetricKit callbacks stay Swift 6 strict-concurrency safe.
private enum DiagnosticsLog {
    static let logger = Logger(subsystem: "com.everfolkstudio.infiltrado", category: "Diagnostics")

    static func write(_ message: String) {
        logger.info("\(message, privacy: .public)")
    }
}
#endif
