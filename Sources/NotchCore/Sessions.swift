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
            lastActivity: last
        )
    }

    /// Reads all live sessions. Falls back to process detection if the registry folder is missing.
    public static func load(
        sessionsDir: URL = ClaudePaths.sessions,
        projectsDir: URL = ClaudePaths.projects,
        isAlive: (Int32) -> Bool = ProcessProbe.isAlive
    ) -> [ClaudeSession] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: sessionsDir, includingPropertiesForKeys: nil) else {
            return ProcessProbe.claudeProcesses()
        }
        let transcripts = transcriptDates(projectsDir)
        var result: [ClaudeSession] = []
        for url in files where url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let probe = parse(data),
                  isAlive(probe.pid) else { continue }   // stale file of a dead process
            result.append(parse(data, transcriptModified: transcripts[probe.id]) ?? probe)
        }
        return result.sorted { $0.lastActivity > $1.lastActivity }
    }

    /// sessionId -> modification date of its transcript (projects/<slug>/<sessionId>.jsonl).
    static func transcriptDates(_ projectsDir: URL) -> [String: Date] {
        let fm = FileManager.default
        var out: [String: Date] = [:]
        let dirs = (try? fm.contentsOfDirectory(at: projectsDir, includingPropertiesForKeys: nil)) ?? []
        for dir in dirs {
            let files = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
            for f in files where f.pathExtension == "jsonl" {
                let date = (try? f.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                if let date { out[f.deletingPathExtension().lastPathComponent] = date }
            }
        }
        return out
    }
}

/// Process-level checks, used to drop stale registry files and as a fallback.
public enum ProcessProbe {
    public static func isAlive(_ pid: Int32) -> Bool {
        kill(pid, 0) == 0 || errno == EPERM
    }

    /// Fallback: every process whose executable is named "claude" counts as a session.
    static func claudeProcesses() -> [ClaudeSession] {
        var pids = [pid_t](repeating: 0, count: 4096)
        let n = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard n > 0 else { return [] }
        var nameBuf = [CChar](repeating: 0, count: 256)
        return pids.prefix(Int(n)).compactMap { pid in
            guard proc_name(pid, &nameBuf, UInt32(nameBuf.count)) > 0,
                  String(cString: nameBuf) == "claude" else { return nil }
            return ClaudeSession(id: "pid-\(pid)", pid: pid, cwd: "", name: "claude (pid \(pid))",
                                 entrypoint: "unknown", activity: .waiting, lastActivity: Date())
        }
    }
}
