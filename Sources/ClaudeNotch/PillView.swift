import NotchCore
import SwiftUI

/// The notch-style pill: flat top (it hangs from the screen edge), rounded bottom.
struct PillView: View {
    let model: NotchModel
    let settings: AppSettings
    @Environment(PillState.self) private var state

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if state.expanded {
                details.transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, state.expanded ? 14 : 8)
        .frame(width: pillWidth, alignment: .leading)
        .background(
            UnevenRoundedRectangle(bottomLeadingRadius: state.expanded ? 22 : 16,
                                   bottomTrailingRadius: state.expanded ? 22 : 16)
                .fill(.black)
        )
        .onGeometryChange(for: CGSize.self, of: \.size) { state.contentSize = $0 }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { state.pinned.toggle() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }

    /// On notched screens the pill must be wider than the notch, or its content hides behind the camera.
    private var pillWidth: CGFloat {
        let base: CGFloat = state.expanded ? 380 : 220
        return state.notch.width > 0 ? max(base, state.notch.width + 170) : base
    }

    // MARK: Collapsed row (always visible)

    private var header: some View {
        HStack(spacing: 8) {
            StatusDot(active: model.anyBusy)
            Text(model.runningCount == 0 ? "idle" : "\(model.runningCount) running")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
            Spacer(minLength: 8)
            UsageBar(fraction: model.usage.fraction).frame(width: 56, height: 5)
            if state.pinned {
                Image(systemName: "pin.fill").font(.system(size: 9)).foregroundStyle(.secondary)
            }
        }
        // Match the notch height so the row sits beside the camera, not under it.
        .frame(height: max(18, state.notch.height - 16))
    }

    // MARK: Expanded details

    private var details: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.sessions.isEmpty {
                Text("No Claude Code sessions running").font(.system(size: 11)).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 6) {
                    ForEach(model.sessions.prefix(6)) { SessionRow(session: $0, now: model.now) }
                    if model.sessions.count > 6 {
                        Text("+\(model.sessions.count - 6) more").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
            }
            Divider().overlay(Color.white.opacity(0.15))
            UsageDetails(usage: model.usage, reading: model.planReading,
                         calibrated: settings.usingCalibratedCap, now: model.now)
        }
    }
}

private struct StatusDot: View {
    let active: Bool
    var body: some View {
        // phaseAnimator restarts whenever `active` flips, so the pulse also starts mid-session.
        Circle()
            .fill(active ? Color.green : Color.gray)
            .frame(width: 8, height: 8)
            .phaseAnimator(active ? [1.0, 0.4] : [1.0]) { dot, opacity in
                dot.opacity(opacity)
            } animation: { _ in .easeInOut(duration: 0.9) }
    }
}

struct UsageBar: View {
    let fraction: Double
    var color: Color { fraction >= 0.9 ? .red : fraction >= 0.7 ? .orange : .white }
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.18))
                Capsule().fill(color).frame(width: max(g.size.width * fraction, fraction > 0 ? 3 : 0))
            }
        }
        .animation(.easeOut(duration: 0.4), value: fraction)
    }
}

private struct SessionRow: View {
    let session: ClaudeSession
    let now: Date
    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(session.activity == .running ? Color.green : Color.yellow).frame(width: 6, height: 6)
            Text(session.projectName).font(.system(size: 12, weight: .medium)).lineLimit(1).truncationMode(.middle)
            Text(session.entrypoint == "claude-desktop" ? "desktop" : session.entrypoint)
                .font(.system(size: 10)).foregroundStyle(.secondary)
            Spacer()
            Text(Format.ago(session.lastActivity, now: now)).font(.system(size: 10)).foregroundStyle(.secondary).monospacedDigit()
            Text(session.activity.rawValue)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(session.activity == .running ? .green : .yellow)
                .frame(width: 48, alignment: .trailing)
        }
    }
}

private struct UsageDetails: View {
    let usage: UsageSnapshot
    let reading: PlanReading?
    let calibrated: Bool
    let now: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Usage, current 5h window").font(.system(size: 11, weight: .semibold))
                Spacer()
                Text("ESTIMATED").font(.system(size: 9, weight: .bold)).padding(.horizontal, 5).padding(.vertical, 1)
                    .background(Capsule().stroke(Color.white.opacity(0.35)))
                    .foregroundStyle(.secondary)
            }
            UsageBar(fraction: usage.fraction).frame(height: 6)
            HStack {
                Text("\(Format.tokens(usage.tokens)) of \(Format.tokens(usage.cap)) tokens")
                Spacer()
                Text("~\(Int((usage.fraction * 100).rounded()))%").fontWeight(.semibold)
            }
            .font(.system(size: 11)).monospacedDigit()
            Group {
                if let reset = usage.resetAt {
                    Text("Resets in \(Format.duration(reset.timeIntervalSince(now))) (\(reset.formatted(date: .omitted, time: .shortened)))")
                } else {
                    Text("No active window. It starts with your next message.")
                }
                Text("+\(Format.tokens(usage.cacheReadTokens)) cache reads, not counted. "
                     + (calibrated ? "Cap derived from the Claude app's reading." : "Cap is set in the menu bar."))
            }
            .font(.system(size: 10)).foregroundStyle(.secondary)
            if let r = reading {
                // Real numbers from the Claude app, but only as fresh as its last saved sample.
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal").font(.system(size: 10))
                    Text("Claude app: \(r.fiveHourPercent)% of 5h"
                         + (r.weeklyPercent.map { ", \($0)% of week" } ?? "")
                         + " · \(r.date.formatted(date: .omitted, time: .shortened)), \(Format.ago(r.date, now: now))")
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
            }
        }
    }
}

enum Format {
    static func tokens(_ n: Int) -> String {
        switch n {
        case 1_000_000...: return String(format: "%.1fM", Double(n) / 1_000_000)
        case 1_000...: return String(format: "%.0fk", Double(n) / 1_000)
        default: return "\(n)"
        }
    }
    static func duration(_ t: TimeInterval) -> String {
        let m = max(0, Int(t) / 60)
        return m >= 60 ? "\(m / 60)h \(String(format: "%02d", m % 60))m" : "\(m)m"
    }
    static func ago(_ d: Date, now: Date) -> String {
        let s = max(0, Int(now.timeIntervalSince(d)))
        switch s {
        case ..<10: return "now"
        case ..<60: return "\(s)s ago"
        case ..<3600: return "\(s / 60)m ago"
        default: return "\(s / 3600)h ago"
        }
    }
}
