import Foundation
import CarPlay
import UIKit

/// A short running log kept on the phone: when the truck stopped answering, when iOS paused the
/// app itself, and when trips closed. Read it after a drive where CarPlay froze.
/// It only records; it never changes how the app behaves.
@MainActor
final class DiagnosticsLog {
    static let shared = DiagnosticsLog()

    private static let key = "diagnostics.log.v1"
    private static let maxLines = 1000
    /// A gap between clock ticks this long means the app was paused (its timers stopped).
    private static let pausedAfter: TimeInterval = 20
    /// No truck data for this long, while the app was running, counts as a stall.
    private static let stalledAfter: TimeInterval = 10

    private(set) var lines: [String]
    private var lastBeat = Date()
    private var lastReading: Date?
    private var reportedStall = false
    private var connected = false
    private var watchingScenes = false
    private var timer: Timer?
    private let stamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d HH:mm:ss"
        return formatter
    }()

    private init() {
        lines = UserDefaults.standard.stringArray(forKey: Self.key) ?? []
    }

    /// Newest first, ready to read or share.
    var text: String { lines.reversed().joined(separator: "\n") }

    func note(_ message: String) {
        lines.append("\(stamp.string(from: Date()))  \(message)")
        if lines.count > Self.maxLines { lines.removeFirst(lines.count - Self.maxLines) }
        UserDefaults.standard.set(lines, forKey: Self.key)
    }

    func clear() {
        lines = []
        UserDefaults.standard.removeObject(forKey: Self.key)
    }

    /// Once every 30 s while CarPlay is up: whether the refresh timer ran on time and how much it sent.
    func carPlayRefresh(seconds: Int, pushes: Int, dials: Int, dataAge: TimeInterval?) {
        let age = dataAge.map { String(format: "%.1f s", $0) } ?? "none"
        note("CarPlay refresh: \(pushes) updates (\(dials) dials) in \(seconds) s, truck data \(age) old")
    }

    // MARK: Adapter

    func adapterConnected() {
        connected = true
        lastReading = Date()
        lastBeat = Date()
        reportedStall = false
        note("adapter connected")
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    func adapterEnded(_ why: String) {
        guard connected else { return }
        connected = false
        timer?.invalidate()
        timer = nil
        note("adapter \(why)")
    }

    func readingArrived() {
        let now = Date()
        if let last = lastReading, now.timeIntervalSince(last) >= Self.stalledAfter {
            note("truck data back after \(Int(now.timeIntervalSince(last))) s")
        }
        lastReading = now
        reportedStall = false
    }

    /// Runs every 5 seconds while connected. A long gap between ticks means iOS paused the app;
    /// a quiet truck with steady ticks means the adapter stopped answering.
    private func tick() {
        let now = Date()
        let gap = now.timeIntervalSince(lastBeat)
        lastBeat = now
        if gap >= Self.pausedAfter {
            note("app was paused for \(Int(gap)) s (its timers stopped)")
            return
        }
        if let last = lastReading, !reportedStall, now.timeIntervalSince(last) >= Self.stalledAfter {
            reportedStall = true
            note("no truck data for \(Int(now.timeIntervalSince(last))) s while the app was running")
        }
    }

    // MARK: Screens

    /// Logs the phone screen and the CarPlay screen coming and going.
    func watchScenes() {
        guard !watchingScenes else { return }
        watchingScenes = true
        let events: [(Notification.Name, String)] = [
            (UIScene.willConnectNotification, "connected"),
            (UIScene.didActivateNotification, "active"),
            (UIScene.willDeactivateNotification, "inactive"),
            (UIScene.didEnterBackgroundNotification, "in the background"),
            (UIScene.willEnterForegroundNotification, "coming to the foreground"),
            (UIScene.didDisconnectNotification, "disconnected"),
        ]
        for (name, label) in events {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
                let isCarPlay = (notification.object as? UIScene)?.session.role == .carTemplateApplication
                Task { @MainActor in self?.note("\(isCarPlay ? "CarPlay screen" : "Phone screen") \(label)") }
            }
        }
    }
}
