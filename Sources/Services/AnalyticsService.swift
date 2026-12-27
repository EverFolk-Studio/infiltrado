import Foundation

// MARK: - Analytics Event Types

/// Events that can be tracked by the analytics system.
/// All events are `Sendable` so they can be passed across concurrency boundaries.
public enum AnalyticsEvent: String, Sendable {
    case roundStarted
    case roundCompleted
    case roundAbandoned
    case customDeckCreated
    case sharePlayConnected
}

// MARK: - Analytics Tracking Protocol

/// A protocol for tracking analytics events. Implementations decide where events go
/// (e.g., no‑op, logging, privacy‑first first‑party storage).
/// Conforming types must be `Sendable` to avoid actor-isolation violations.
public protocol AnalyticsTracking: Sendable {
    func track(_ event: AnalyticsEvent, metadata: [String: String])
}

// MARK: - NoOp Analytics Tracker

/// Default tracker that does nothing externally. Preserves `NSPrivacyTracking: false`
/// by never making network calls or sending data off‑device.
/// `Sendable` conformance ensures it can be used across actor boundaries safely.
public final class NoOpAnalyticsTracker: AnalyticsTracking, Sendable {
    public init() {}

    public func track(_ event: AnalyticsEvent, metadata: [String: String] = [:]) {
        // Intentionally no‑op: no network, no persistent storage, fully private.
    }
}

// MARK: - Analytics Service

/// An `Observable` service that injects an `AnalyticsTracking` dependency and
/// exposes convenience methods so views and model logic can record events
/// without knowing the underlying tracker implementation.
@MainActor
@Observable
final class AnalyticsService {
    /// The concrete tracker instance used to send events off‑device or to storage.
    let tracking: AnalyticsTracking

    /// Default initializer with the production no‑op tracker (private‑only, zero cost).
    public init(tracking: AnalyticsTracking = NoOpAnalyticsTracker()) {
        self.tracking = tracking
    }

    // MARK: - Convenience methods

    /// Record that a round has started.
    public func roundStarted(metadata: [String: String] = [:]) {
        tracking.track(.roundStarted, metadata: metadata)
    }

    /// Record that a round has completed successfully.
    public func roundCompleted(metadata: [String: String] = [:]) {
        tracking.track(.roundCompleted, metadata: metadata)
    }

    /// Record that a round was abandoned (e.g. user exited mid‑round).
    public func roundAbandoned(metadata: [String: String] = [:]) {
        tracking.track(.roundAbandoned, metadata: metadata)
    }

    /// Record that a custom deck was created.
    public func customDeckCreated(metadata: [String: String] = [:]) {
        tracking.track(.customDeckCreated, metadata: metadata)
    }

    /// Record that SharePlay connected (or disconnected state changed).
    public func sharePlayConnected(metadata: [String: String] = [:]) {
        tracking.track(.sharePlayConnected, metadata: metadata)
    }
}