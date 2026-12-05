import Darwin
import Foundation

/// One running Claude Code session, as shown in the pill.
public struct ClaudeSession: Identifiable, Equatable, Sendable {
    public enum Activity: String, Sendable { case running, waiting }

    public let id: String          // sessionId (or "pid-<n>" for the process fallback)
    public let pid: Int32
    public let cwd: String
    public let name: String
    public let entrypoint: String  // "cli", "claude-desktop", ...
    public let activity: Activity
    public let lastActivity: Date
    public let startedAt: Date?

    public var projectName: String {
        cwd.isEmpty ? name : URL(fileURLWithPath: cwd).lastPathComponent
    }
}

/// Raw shape of ~/.claude/sessions/<pid>.json. Undocumented internal format, so every field is optional.
struct SessionFile: Decodable {
    let pid: Int32?
    let sessionId: String?
    let cwd: String?
    let name: String?
    let entrypoint: String?
    let status: String?
    let updatedAt: Double?        // ms since epoch
    let statusUpdatedAt: Double?
    let startedAt: Double?
}

public enum SessionReader {
    /// Parses one registry file. Returns nil if it is not a usable session record.
    public static func parse(_ data: Data, transcriptModified: Date? = nil) -> ClaudeSession? {
        guard let f = try? JSONDecoder().decode(SessionFile.self, from: data),
              let pid = f.pid, pid > 0 else { return nil }
        let ms = f.updatedAt ?? f.statusUpdatedAt ?? f.startedAt ?? 0
        var last = Date(timeIntervalSince1970: ms / 1000)
        if let t = transcriptModified, t > last { last = t }
        return ClaudeSession(
            id: f.sessionId ?? "pid-\(pid)",
            pid: pid,
            cwd: f.cwd ?? "",
            name: f.name ?? "claude",
            entrypoint: f.entrypoint ?? "unknown",
            activity: f.status == "busy" ? .running : .waiting,
            lastActivity: last,
            startedAt: f.startedAt.map { Date(timeIntervalSince1970: $0 / 1000) }
        )
    }

    /// Reads all live sessions. Falls back to process detection if the registry folder is missing.
    public static func load(
        sessionsDir: URL = ClaudePaths.sessions,
        projectsDir: URL = ClaudePaths.projects,
        isAlive: (Int32, Date?) -> Bool = ProcessProbe.isAlive
    ) -> [ClaudeSession] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: sessionsDir, includingPropertiesForKeys: nil) else {
            return ProcessProbe.claudeProcesses()
        }
        var result: [ClaudeSession] = []
        for url in files where url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let probe = parse(data),
                  isAlive(probe.pid, probe.startedAt) else { continue }   // stale file of a dead process
            let transcript = transcriptURL(projectsDir: projectsDir, cwd: probe.cwd, sessionId: probe.id)
            let modified = (try? transcript.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            result.append(parse(data, transcriptModified: modified) ?? probe)
        }
        return result.sorted { $0.lastActivity > $1.lastActivity }
    }

    /// Claude Code stores a session's transcript at projects/<cwd with every non-alphanumeric char as "-">/<sessionId>.jsonl.
    /// Looking it up directly avoids scanning every project folder once a second.
    static func transcriptURL(projectsDir: URL, cwd: String, sessionId: String) -> URL {
        let slug = String(cwd.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" })
        return projectsDir.appendingPathComponent(slug).appendingPathComponent("\(sessionId).jsonl")
    }
}

/// Process-level checks, used to drop stale registry files and as a fallback.
public enum ProcessProbe {
    /// True if `pid` runs and (when known) is the same process that registered the session.
    /// macOS reuses PIDs, so a leftover file could otherwise match an unrelated new process.
    public static func isAlive(_ pid: Int32, startedAt: Date?) -> Bool {
        guard kill(pid, 0) == 0 || errno == EPERM else { return false }
        guard let startedAt, let procStart = processStart(pid) else { return true }
        return procStart <= startedAt.addingTimeInterval(2)
    }

    static func processStart(_ pid: Int32) -> Date? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return Date(timeIntervalSince1970: Double(info.pbi_start_tvsec) + Double(info.pbi_start_tvusec) / 1_000_000)
    }

    /// Fallback: every process whose executable is named "claude" counts as a session.
    static func claudeProcesses() -> [ClaudeSession] {
        var pids = [pid_t](repeating: 0, count: 4096)
        let n = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard n > 0 else { return [] }
        var nameBuf = [UInt8](repeating: 0, count: 256)
        return pids.prefix(Int(n)).compactMap { pid in
            let len = proc_name(pid, &nameBuf, UInt32(nameBuf.count))
            guard len > 0, String(decoding: nameBuf.prefix(Int(len)), as: UTF8.self) == "claude" else { return nil }
            return ClaudeSession(id: "pid-\(pid)", pid: pid, cwd: "", name: "claude (pid \(pid))",
                                 entrypoint: "unknown", activity: .waiting, lastActivity: Date(), startedAt: nil)
        }
    }
}
