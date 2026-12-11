// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 MacHorus contributors

import AppKit
import Darwin

/// `-debug.windowScroll <seconds>` (with `-debug.panelWindow <tab>`) scrolls
/// the preview window's page back and forth for that long, like a fast
/// flick held on, then prints the process and main-thread CPU it took
/// next to an idle window of the same length, and quits.
/// `-debug.scrollStep <pt>` sets the move per frame (default 40).
@MainActor
enum WindowScrollBench {
    static func run(window: NSWindow, seconds: Double) async {
        try? await Task.sleep(for: .seconds(6))  // first rounds and sizing settle
        // `-debug.scrollInner YES`: the scroll view inside a card with the
        // most to scroll (the process list) instead of the page.
        let inner = UserDefaults.standard.bool(forKey: "debug.scrollInner")
        guard let root = window.contentView,
            let scrollView = inner ? innerScrollView(in: root) : outermostScrollView(in: root)
        else {
            print("scrollbench: no scroll view")
            NSApp.terminate(nil)
            return
        }
        print(
            String(
                format: "scrollbench view: content %.0f pt, visible %.0f pt",
                scrollView.documentView?.frame.height ?? 0, scrollView.contentView.bounds.height))
        let step = UserDefaults.standard.double(forKey: "debug.scrollStep")
        let idle = await measure(seconds: seconds) {}
        // `-debug.mouseMoves YES`: pointer moves over the page instead of scrolling.
        let moves = UserDefaults.standard.bool(forKey: "debug.mouseMoves")
        let scrolling = await measure(seconds: seconds) {
            if moves {
                await moveMouse(in: window, seconds: seconds)
            } else {
                await scroll(scrollView, by: step > 0 ? step : 40, seconds: seconds)
            }
        }
        func line(_ name: String, _ value: (Double, Double)) -> String {
            String(
                format: "scrollbench %@: process %.1f %% main %.1f %%", name, value.0 / seconds / 10,
                value.1 / seconds / 10)
        }
        print(line("idle", idle))
        print(line("scroll", scrolling))
        fflush(stdout)
        NSApp.terminate(nil)
    }

    /// Process and main-thread CPU in ms while `work` runs (at least `seconds`).
    private static func measure(seconds: Double, _ work: () async -> Void) async -> (Double, Double) {
        let start = ContinuousClock.now
        let before = processMilliseconds()
        let mainBefore = mainThreadMilliseconds()
        await work()
        let rest = Duration.seconds(seconds) - start.duration(to: .now)
        if rest > .zero { try? await Task.sleep(for: rest) }
        return (processMilliseconds() - before, mainThreadMilliseconds() - mainBefore)
    }

    private static func scroll(_ scrollView: NSScrollView, by delta: CGFloat, seconds: Double) async {
        let clip = scrollView.contentView
        let end = ContinuousClock.now + .seconds(seconds)
        var direction: CGFloat = 1
        while ContinuousClock.now < end {
            let maxY = max(0, (scrollView.documentView?.frame.height ?? 0) - clip.bounds.height)
            var y = clip.bounds.origin.y + delta * direction
            if y > maxY || y < 0 {
                direction = -direction
                y = min(max(0, y), maxY)
            }
            clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: y))
            scrollView.reflectScrolledClipView(clip)
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    /// Pointer moves across the window, as a quick hand would make them.
    private static func moveMouse(in window: NSWindow, seconds: Double) async {
        let size = window.frame.size
        let end = ContinuousClock.now + .seconds(seconds)
        var phase = 0.0
        while ContinuousClock.now < end {
            phase += 0.07
            let point = NSPoint(
                x: size.width * (0.5 + 0.45 * sin(phase * 1.3)), y: size.height * (0.5 + 0.45 * sin(phase * 0.7)))
            if let event = NSEvent.mouseEvent(
                with: .mouseMoved, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)
            {
                window.sendEvent(event)
            }
            try? await Task.sleep(for: .milliseconds(8))
        }
    }

    private static func innerScrollView(in root: NSView) -> NSScrollView? {
        var all: [NSScrollView] = []
        func collect(_ view: NSView) {
            if let scrollView = view as? NSScrollView { all.append(scrollView) }
            view.subviews.forEach(collect)
        }
        collect(root)
        func room(_ scrollView: NSScrollView) -> CGFloat {
            (scrollView.documentView?.frame.height ?? 0) - scrollView.frame.height
        }
        return all.dropFirst().max { room($0) < room($1) }
    }

    private static func outermostScrollView(in view: NSView) -> NSScrollView? {
        if let scrollView = view as? NSScrollView { return scrollView }
        for subview in view.subviews {
            if let found = outermostScrollView(in: subview) { return found }
        }
        return nil
    }

    private static func processMilliseconds() -> Double {
        var usage = rusage()
        guard getrusage(RUSAGE_SELF, &usage) == 0 else { return 0 }
        func milliseconds(_ time: timeval) -> Double { Double(time.tv_sec) * 1_000 + Double(time.tv_usec) / 1_000 }
        return milliseconds(usage.ru_utime) + milliseconds(usage.ru_stime)
    }

    private static func mainThreadMilliseconds() -> Double {
        var info = thread_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<integer_t>.size)
        let port = mach_thread_self()
        defer { mach_port_deallocate(mach_task_self_, port) }
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                thread_info(port, thread_flavor_t(THREAD_BASIC_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        func milliseconds(_ time: time_value_t) -> Double {
            Double(time.seconds) * 1_000 + Double(time.microseconds) / 1_000
        }
        return milliseconds(info.user_time) + milliseconds(info.system_time)
    }
}
