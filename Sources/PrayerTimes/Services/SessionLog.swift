import AppKit
import Foundation
import OSLog

/// Records how each run of the app ended, locally only.
/// If a run stops without passing through `end()`, the next launch notes it as unexpected.
/// File: Application Support/PrayerTimes/session-log.txt (inside the sandbox container).
@MainActor
final class SessionLog {
    static let shared = SessionLog()

    enum QuitReason: String {
        case user = "quit chosen in the app"
        case session = "log out, restart or shut down"
        case external = "asked to quit by another process (update, Activity Monitor, script)"
        case unknown = "terminate() without a known reason"
    }

    struct Session: Codable, Equatable {
        var version: String
        var startedAt: Date
        var lastSeen: Date
    }

    private let folder: URL
    private let logger = Logger(subsystem: "com.lutfullahkabalak.prayertimes", category: "session")
    private var session: Session?
    private var reason: QuitReason = .unknown
    private static let maxLines = 200

    init(folder: URL = PrayerCache.folderURL()) {
        self.folder = folder
    }

    private var markerURL: URL { folder.appendingPathComponent("session.json") }
    var logURL: URL { folder.appendingPathComponent("session-log.txt") }

    func begin(now: Date = Date()) {
        if let previous = loadMarker() {
            append("UNEXPECTED END of \(previous.version): started \(stamp(previous.startedAt)), last alive \(stamp(previous.lastSeen))")
        }
        let info = Bundle.main.infoDictionary
        let version = "\(info?["CFBundleShortVersionString"] ?? "?") (\(info?["CFBundleVersion"] ?? "?"))"
        session = Session(version: version, startedAt: now, lastSeen: now)
        saveMarker()
        append("start \(version)")
    }

    func heartbeat(now: Date = Date()) {
        guard session != nil else { return }
        session?.lastSeen = now
        saveMarker()
    }

    func willQuit(_ reason: QuitReason) {
        self.reason = reason
    }

    /// Works out who asked for termination when it was not our own Quit command.
    func noteTermination() {
        guard reason == .unknown, let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == kAEQuitApplication else { return }
        let why = event.attributeDescriptor(forKeyword: AEKeyword(kAEQuitReason))?.enumCodeValue
        reason = why == nil || why == 0 ? .external : .session
    }

    func end() {
        guard session != nil else { return }
        append("end: \(reason.rawValue)")
        session = nil
        try? FileManager.default.removeItem(at: markerURL)
    }

    private func loadMarker() -> Session? {
        guard let data = try? Data(contentsOf: markerURL) else { return nil }
        return try? JSONDecoder().decode(Session.self, from: data)
    }

    private func saveMarker() {
        guard let session, let data = try? JSONEncoder().encode(session) else { return }
        try? data.write(to: markerURL, options: .atomic)
    }

    private func append(_ line: String) {
        logger.notice("\(line, privacy: .public)")
        var lines = (try? String(contentsOf: logURL, encoding: .utf8))?
            .split(separator: "\n").map(String.init) ?? []
        lines.append("\(stamp(Date()))  \(line)")
        let text = lines.suffix(Self.maxLines).joined(separator: "\n") + "\n"
        try? text.write(to: logURL, atomically: true, encoding: .utf8)
    }

    private func stamp(_ date: Date) -> String {
        date.formatted(.iso8601.year().month().day().dateSeparator(.dash).time(includingFractionalSeconds: false).timeSeparator(.colon))
    }
}
