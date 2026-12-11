//
//  FloatingTimer.swift
//  Breaks
//
//  A small round timer that floats over all windows and moves away from
//  the mouse. Hold ⌥ (Option) to catch it: then click = start/pause,
//  drag = move it. Turn it on or off in Settings → Window.
//

import SwiftUI
import AppKit
import Combine

// MARK: - Controller

final class FloatingTimerController: ObservableObject {
    private var panel: NSPanel?
    private weak var timer: BreakTimer?
    private var poll: Timer?
    private var bag = Set<AnyCancellable>()
    private var isMoving = false

    static let size: CGFloat = 84
    private let positionKey = "floatingTimerOrigin"

    func attach(to timer: BreakTimer) {
        guard self.timer == nil else { return }
        self.timer = timer
        timer.settings.$floatingTimerEnabled
            .receive(on: DispatchQueue.main)
            .sink { [weak self] on in on ? self?.show() : self?.hide() }
            .store(in: &bag)
    }

    // MARK: Show / hide

    private func show() {
        guard let timer else { return }
        if panel == nil { panel = makePanel(timer: timer) }
        panel?.orderFrontRegardless()
        poll?.invalidate()
        poll = Timer.scheduledTimer(withTimeInterval: 1.0 / 40.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.step() }
        }
    }

    private func hide() {
        poll?.invalidate()
        poll = nil
        panel?.orderOut(nil)
    }

    private func makePanel(timer: BreakTimer) -> NSPanel {
        let s = Self.size
        let p = NSPanel(contentRect: NSRect(origin: savedOrigin(), size: NSSize(width: s, height: s)),
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.hidesOnDeactivate = false
        p.isMovableByWindowBackground = true
        p.ignoresMouseEvents = true
        p.contentView = NSHostingView(rootView: FloatingTimerView(timer: timer, clock: timer.clock, settings: timer.settings))
        return p
    }

    // MARK: Run away from the mouse

    private func step() {
        guard let panel, panel.isVisible else { return }
        let catching = NSEvent.modifierFlags.contains(.option)
        panel.ignoresMouseEvents = !catching
        if catching {
            saveOrigin(panel.frame.origin)
            return
        }
        guard !isMoving else { return }

        let mouse = NSEvent.mouseLocation
        let frame = panel.frame
        let center = CGPoint(x: frame.midX, y: frame.midY)
        let dx = center.x - mouse.x
        let dy = center.y - mouse.y
        let dist = hypot(dx, dy)
        let trigger = Self.size / 2 + 55
        guard dist < trigger else { return }

        // Push the timer straight away from the mouse.
        var dir = dist < 1 ? CGVector(dx: 1, dy: 0) : CGVector(dx: dx / dist, dy: dy / dist)
        if dist < 1 { dir = CGVector(dx: Bool.random() ? 1 : -1, dy: 0) }
        let push = trigger + 45
        var target = CGPoint(x: mouse.x + dir.dx * push, y: mouse.y + dir.dy * push)

        let screen = screenFor(point: center)?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
        target = clamp(target, in: screen)

        // Stuck in a corner or at an edge: jump to the other side of the screen.
        if hypot(target.x - mouse.x, target.y - mouse.y) < trigger {
            let mirrored = CGPoint(x: screen.midX * 2 - mouse.x, y: screen.midY * 2 - mouse.y)
            target = clamp(mirrored, in: screen)
        }

        let half = Self.size / 2
        let newFrame = NSRect(x: target.x - half, y: target.y - half, width: Self.size, height: Self.size)
        isMoving = true
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(newFrame, display: true)
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                self?.isMoving = false
                self?.saveOrigin(newFrame.origin)
            }
        })
    }

    private func clamp(_ p: CGPoint, in r: NSRect) -> CGPoint {
        let inset = Self.size / 2 + 8
        return CGPoint(x: min(max(p.x, r.minX + inset), r.maxX - inset),
                       y: min(max(p.y, r.minY + inset), r.maxY - inset))
    }

    private func screenFor(point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(point) }
    }

    // MARK: Position memory

    private func savedOrigin() -> CGPoint {
        if let s = UserDefaults.standard.string(forKey: positionKey) {
            let p = NSPointFromString(s)
            if NSScreen.screens.contains(where: { $0.visibleFrame.contains(p) }) { return p }
        }
        let r = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        return CGPoint(x: r.maxX - Self.size - 24, y: r.maxY - Self.size - 24)
    }

    private func saveOrigin(_ p: CGPoint) {
        UserDefaults.standard.set(NSStringFromPoint(p), forKey: positionKey)
    }
}

// MARK: - View

struct FloatingTimerView: View {
    @ObservedObject var timer: BreakTimer
    @ObservedObject var clock: TickClock
    @ObservedObject var settings: TimerSettings

    var body: some View {
        let accent = settings.accentColor
        ZStack {
            Circle().fill(.ultraThinMaterial)
            Circle()
                .stroke(Color.secondary.opacity(0.18), lineWidth: 5)
                .padding(5)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(accent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(5)
                .animation(.linear(duration: 0.5), value: progress)
            VStack(spacing: 1) {
                Image(systemName: timer.isRunning ? timer.mode.icon : "pause.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(timer.isRunning ? accent : .secondary)
                Text(timer.formatted(clock.remaining))
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .frame(width: FloatingTimerController.size, height: FloatingTimerController.size)
        .contentShape(Circle())
        .onTapGesture {
            timer.isRunning ? timer.pause() : timer.start()
        }
        .help("Hold ⌥ to catch me. Click: start / pause. Drag: move.")
    }

    private var progress: Double {
        guard timer.duration > 0 else { return 0 }
        return min(1, max(0, 1 - Double(clock.remaining) / Double(timer.duration)))
    }
}
