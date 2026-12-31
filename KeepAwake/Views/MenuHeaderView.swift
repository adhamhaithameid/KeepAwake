import SwiftUI

// MARK: - MenuHeaderView

/// Live header view embedded in the NSMenu.
/// Uses @ObservedObject so it updates in real-time as the session state changes —
/// including showing/hiding the Stop button without rebuilding the NSMenu.
///
/// ## Accessibility
/// - Status text ("Active"/"Inactive") is marked as a header trait.
/// - Countdown text ("14m 51s remaining") is read verbatim by VoiceOver.
/// - The pulsing dot + ring are hidden from VoiceOver (decorative).
/// - Stop button has a label + hint describing the destructive action.
struct MenuHeaderView: View {
    @ObservedObject var controller: KeepAwakeController
    let onStop: () -> Void

    private var isActive: Bool { controller.isActive }
    private var session: ActivationSession? { controller.activeSession }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            VStack(spacing: 0) {

                // ── Status row ──────────────────────────────────────────
                HStack(spacing: 10) {
                    // Pulsing dot + circular progress ring
                    ZStack {
                        if let progress = sessionProgress(at: timeline.date) {
                            Circle()
                                .stroke(Color.green.opacity(0.15), lineWidth: 2)
                                .frame(width: 24, height: 24)
                            Circle()
                                .trim(from: 0, to: CGFloat(1 - progress))
                                .stroke(
                                    AngularGradient(colors: [.green, .green.opacity(0.3)], center: .center),
                                    style: StrokeStyle(lineWidth: 2, lineCap: .round)
                                )
                                .frame(width: 24, height: 24)
                                .rotationEffect(.degrees(-90))
                                .animation(.linear(duration: 0.5), value: progress)
                        }
                        PulsingDot(isActive: isActive)
                    }
                    .frame(width: 28)
                    .accessibilityHidden(true)

                    // Status text + detail
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isActive ? "Active" : "Inactive")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isActive ? Color.green : Color.secondary)
                            .accessibilityAddTraits(.isHeader)

                        if let detail = detailText(at: timeline.date) {
                            Text(detail)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(Color.secondary)
                                .contentTransition(.numericText())
                                .animation(.easeInOut(duration: 0.15), value: detail)
                                .accessibilityLabel(detail)
                        }

                        if controller.settings.deactivateBelowThreshold,
                           let batt = controller.currentBatteryLevel {
                            Text("Battery \(batt)% — stops at \(controller.settings.batteryThreshold)%")
                                .font(.system(size: 10))
                                .foregroundStyle(
                                    batt <= controller.settings.batteryThreshold + 5
                                        ? Color.orange : Color.secondary.opacity(0.7)
                                )
                                .accessibilityLabel("Battery at \(batt) percent. Session stops at \(controller.settings.batteryThreshold) percent.")
                        }
                    }

                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 10)

                // ── Assertion error banner ──────────────────────────────
                if let errorMsg = controller.lastAssertionError {
                    Divider().opacity(0.35).padding(.horizontal, 12)
                    HStack(spacing: 5) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Color.orange)
                        Text(errorMsg)
                            .font(.system(size: 10))
                            .foregroundStyle(Color.orange)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .accessibilityLabel("Error: \(errorMsg)")
                }

                // ── Stop Session button ─────────────────────────────────
                if isActive {
                    Divider().opacity(0.35).padding(.horizontal, 12)

                    Button(action: onStop) {
                        HStack(spacing: 5) {
                            Image(systemName: "stop.circle.fill")
                                .font(.system(size: 12, weight: .semibold))
                            Text("Stop Session")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(Color.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(0.08),
                                    in: RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Stop session")
                    .accessibilityHint("Ends the current KeepAwake session")
                    .padding(.horizontal, 12)
                    .padding(.top, 6)
                    .padding(.bottom, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .frame(maxWidth: .infinity)
            .animation(.easeInOut(duration: 0.2), value: isActive)
        }
    }

    // MARK: - Helpers

    private func sessionProgress(at now: Date) -> Double? {
        guard let s = session, let endsAt = s.endsAt else { return nil }
        let total = endsAt.timeIntervalSince(s.startedAt)
        guard total > 0 else { return nil }
        return min(max(now.timeIntervalSince(s.startedAt) / total, 0), 1)
    }

    private func detailText(at now: Date) -> String? {
        guard let s = session else { return nil }
        if s.duration.isIndefinite { return "Indefinitely" }
        guard let endsAt = s.endsAt else { return nil }
        let rem = max(endsAt.timeIntervalSince(now), 0)
        if rem <= 0 { return "Ending…" }
        let h = Int(rem) / 3600
        let m = (Int(rem) % 3600) / 60
        let sc = Int(rem) % 60
        if h > 0 { return "\(h)h \(m)m \(sc)s remaining" }
        if m > 0 { return "\(m)m \(sc)s remaining" }
        return "\(sc)s remaining"
    }
}


// MARK: - PulsingDot

/// A pulsing activity indicator shown in the menu header.
///
/// ## Race-condition fix (IA-2)
/// The previous implementation used `DispatchQueue.asyncAfter` to reset the
/// `pulse` state on `isActive` change. Rapid activate→stop→activate sequences
/// could leave the timer orphaned and the dot stuck in a half-animated state.
///
/// The fix: derive `pulse` from `isActive` directly inside the view body and
/// let SwiftUI's diffing ensure the animations restart cleanly on each change.
private struct PulsingDot: View {
    let isActive: Bool
    @State private var isPulsing = false

    var body: some View {
        ZStack {
            if isActive {
                Circle()
                    .fill(Color.green.opacity(isPulsing ? 0 : 0.28))
                    .frame(width: isPulsing ? 22 : 10, height: isPulsing ? 22 : 10)
                    .animation(
                        .easeOut(duration: 1.4).repeatForever(autoreverses: false),
                        value: isPulsing
                    )
            }
            Circle()
                .fill(isActive ? Color.green : Color.secondary.opacity(0.35))
                .frame(width: 9, height: 9)
                .scaleEffect(isActive && isPulsing ? 1.12 : 1.0)
                .animation(
                    isActive ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true) : .default,
                    value: isPulsing
                )
                .shadow(color: isActive ? .green.opacity(0.55) : .clear, radius: 4)
        }
        .onAppear {
            if isActive { isPulsing = true }
        }
        .onChange(of: isActive) { newValue in
            // Reset first so SwiftUI sees a value change and restarts animations.
            isPulsing = false
            if newValue {
                // One tick delay lets SwiftUI commit the reset before starting pulse.
                withAnimation(.easeInOut(duration: 0)) { isPulsing = true }
            }
        }
    }
}
