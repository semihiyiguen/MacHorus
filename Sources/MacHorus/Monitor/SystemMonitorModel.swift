// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 MacHorus contributors

import Foundation
import MacHorusCore
import MacHorusMonitor
import Observation

/// Latest monitor readings for the UI. Samples only while a monitor feature
/// is on **and** something shows the values; otherwise nothing runs.
@MainActor
@Observable
final class SystemMonitorModel {
    static let interval: Duration = .seconds(2)
    /// How often the menu bar values refresh is a setting (also while the
    /// panel is open, whose values refresh every 2 s). Each refresh costs
    /// 30–50 ms CPU on an M1, most of it macOS redrawing the status item on
    /// every display (measured 1.0.32, docs/MEASUREMENTS.md).
    static let menuBarIntervals = [1, 2, 3, 5, 10]
    static let defaultMenuBarInterval = 3
    static let menuBarIntervalKey = "menuBarInterval"
    /// Seconds between menu bar refreshes while the panel is closed.
    private(set) var menuBarInterval: Int = {
        let stored = UserDefaults.standard.integer(forKey: SystemMonitorModel.menuBarIntervalKey)
        return menuBarIntervals.contains(stored) ? stored : defaultMenuBarInterval
    }()
    nonisolated static let historyLength = 60
    static let freezesPanel = UserDefaults.standard.bool(forKey: "debug.freezePanel")

    private(set) var cpu: CPUSnapshot?
    private(set) var memory: MemorySnapshot?
    private(set) var disk: DiskSnapshot?
    private(set) var network: NetworkSnapshot?
    private(set) var battery: BatterySnapshot?
    private(set) var thermal: ThermalSnapshot?
    private(set) var gpu: GPUSnapshot?
    private(set) var processes: ProcessesSnapshot?
    /// Seconds since the start, refreshed with every round.
    private(set) var uptime = SystemUptime.uptime()
    private(set) var restartAdvice = RestartAdvisor.advise(uptime: SystemUptime.uptime(), memory: nil)
    /// Whether the reasons of the restart advice are shown.
    var showsRestartReasons = false
    /// Which list the process card shows.
    var processSort = ProcessOrder.cpu
    /// CPU column: load now or CPU time since each app started.
    var processCPUValue = ProcessCPUValue.now
    /// Memory column: now or the highest it reached.
    var processMemoryValue = ProcessMemoryValue.now
    /// Apps with a window, background processes or both (CPU and memory).
    var processKind = ProcessKind.all
    /// The process row whose details are open (one at a time).
    var expandedProcessRow: String?
    /// Network per app, read only while the list is sorted by network.
    @ObservationIgnored let traffic = AppTrafficModel()
    /// Filter text of the process list; empty shows the busiest rows.
    var processQuery = ""
    /// The search field is shown (it replaces its placeholder button).
    var processSearchActive = false
    private(set) var cpuHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var memoryHistory = RingBuffer<Double>(capacity: historyLength)
    /// Download + upload in bytes per second; a direction that cannot be
    /// measured counts as 0 (see NetworkSnapshot).
    private(set) var networkHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var diskHistory = RingBuffer<Double>(capacity: historyLength)
    /// Hottest CPU sensor in °C.
    private(set) var temperatureHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var gpuHistory = RingBuffer<Double>(capacity: historyLength)
    private(set) var enabledMetrics: Set<Metric> = []
    /// Metrics whose last reading was impossible (see `Plausibility`): their
    /// widgets show "?" and say why.
    private(set) var suspicious: Set<Metric> = []
    /// The last impossible readings, newest first (for the diagnosis).
    @ObservationIgnored private(set) var anomalies: [(date: Date, anomaly: Anomaly)] = []
    /// When the current sampling began: "–" right after it means "not yet".
    @ObservationIgnored private(set) var samplingSince: Date?

    /// Every reading lands here first; the observed properties above take
    /// it only while the panel is open (or right when it opens). While the
    /// panel is closed, a round for the menu bar values changed nothing the
    /// hidden panel observes, so its views were not recomputed every 4 s
    /// for nothing (1.0.32). The menu bar and alerts read `latest`.
    struct Readings: Sendable {
        var cpu: CPUSnapshot?
        var memory: MemorySnapshot?
        var disk: DiskSnapshot?
        var network: NetworkSnapshot?
        var battery: BatterySnapshot?
        var thermal: ThermalSnapshot?
        var gpu: GPUSnapshot?
        var processes: ProcessesSnapshot?
        var cpuHistory = RingBuffer<Double>(capacity: historyLength)
        var memoryHistory = RingBuffer<Double>(capacity: historyLength)
        var networkHistory = RingBuffer<Double>(capacity: historyLength)
        var diskHistory = RingBuffer<Double>(capacity: historyLength)
        var temperatureHistory = RingBuffer<Double>(capacity: historyLength)
        var gpuHistory = RingBuffer<Double>(capacity: historyLength)
        /// Counts history changes, so unchanged histories are not copied.
        var historyRevision = 0
    }

    @ObservationIgnored private(set) var latest = Readings()
    /// Metrics with no value to show yet ("–"): changes rarely, so views
    /// that only lay out around a value can watch it instead of the value.
    private(set) var blank: Set<Metric> = [.cpu, .memory, .network, .gpu, .thermal]
    /// Live values drawn outside SwiftUI (`LiveText`, `LiveSparkline`)
    /// redraw themselves after every publish, without the page being
    /// recomputed (1.0.32).
    @ObservationIgnored private var publishHandlers: [ObjectIdentifier: @MainActor () -> Void] = [:]

    func onPublish(owner: AnyObject, _ handler: @escaping @MainActor () -> Void) {
        publishHandlers[ObjectIdentifier(owner)] = handler
    }

    func removePublishHandler(owner: AnyObject) {
        publishHandlers[ObjectIdentifier(owner)] = nil
    }
    @ObservationIgnored private var publishedHistoryRevision = -1

    @ObservationIgnored private let engine: MonitorEngine
    @ObservationIgnored private var viewers = 0
    @ObservationIgnored private var unshown: Set<Metric> = []
    /// Sampled even while the panel is closed (menu bar values, alerts), per owner.
    @ObservationIgnored private var background: [ObjectIdentifier: Set<Metric>] = [:]
    @ObservationIgnored private var isSampling = false
    @ObservationIgnored private var reconcile: Task<Void, Never>?
    /// Called after each delivered round, in the same main-actor turn, so
    /// other values shown with the monitor change in the same redraw.
    @ObservationIgnored private var roundHandlers: [ObjectIdentifier: @MainActor (MonitorSnapshot) -> Void] = [:]

    /// The private interfaces the policy allows, and what this Mac can
    /// measure (read once at launch): for the diagnosis.
    @ObservationIgnored let privateAPIs: Set<PrivateAPI>
    @ObservationIgnored var hardware: HardwareCapabilities?

    /// `privateAPIs`: the private interfaces the policy allows.
    init(privateAPIs: Set<PrivateAPI>) {
        self.privateAPIs = privateAPIs
        engine = MonitorEngine(privateAPIs: privateAPIs)
    }

    var isAnyMetricEnabled: Bool { !enabledMetrics.isEmpty }

    func addRoundHandler(owner: AnyObject, _ handler: @escaping @MainActor (MonitorSnapshot) -> Void) {
        roundHandlers[ObjectIdentifier(owner)] = handler
    }

    func enable(_ metric: Metric) {
        enabledMetrics.insert(metric)
        update()
    }

    func disable(_ metric: Metric) {
        enabledMetrics.remove(metric)
        clear(metric)
        update()
    }

    /// A view that shows monitor values appears or disappears.
    /// Whether the panel shows monitor values (rounds every 2 s).
    var hasViewers: Bool { viewers > 0 }
    /// Counts openings and closings, so a measurement can tell whether the
    /// panel was open during its period.
    @ObservationIgnored private(set) var viewerGeneration = 0

    func addViewer() {
        viewerGeneration += 1
        viewers += 1
        update()
        publish()
    }

    /// Metrics something outside the panel needs all the time.
    func setBackground(_ metrics: Set<Metric>, for owner: AnyObject) {
        let key = ObjectIdentifier(owner)
        guard background[key, default: []] != metrics else { return }
        background[key] = metrics.isEmpty ? nil : metrics
        update()
    }

    /// Metrics the visible page does not show are not sampled (the overview
    /// shows neither processes nor the GPU).
    @ObservationIgnored private var processesPaused = false

    /// Skips the process list in the rounds without stopping or clearing
    /// anything; it is read again right away when resumed.
    func setProcessesPaused(_ paused: Bool) {
        guard paused != processesPaused else { return }
        processesPaused = paused
        Task { [engine] in await engine.setProcessesPaused(paused) }
    }

    func setUnshown(_ metrics: Set<Metric>) {
        guard metrics != unshown else { return }
        // No stale values when the page that shows them comes back.
        for metric in metrics.subtracting(unshown) { clear(metric) }
        unshown = metrics
        update()
    }

    func removeViewer() {
        viewerGeneration += 1
        viewers = max(0, viewers - 1)
        update()
    }

    private func clear(_ metric: Metric) {
        switch metric {
        case .cpu:
            latest.cpu = nil
            latest.cpuHistory.removeAll()
        case .memory:
            latest.memory = nil
            latest.memoryHistory.removeAll()
        case .disk:
            latest.disk = nil
            latest.diskHistory.removeAll()
        case .network:
            latest.network = nil
            latest.networkHistory.removeAll()
        case .power:
            latest.battery = nil
        case .thermal:
            latest.thermal = nil
            latest.temperatureHistory.removeAll()
        case .gpu:
            latest.gpu = nil
            latest.gpuHistory.removeAll()
        case .processes:
            latest.processes = nil
        }
        latest.historyRevision += 1
        // Cleared values disappear at once, open or not.
        publish(force: true)
    }

    func setMenuBarInterval(_ seconds: Int) {
        guard Self.menuBarIntervals.contains(seconds), seconds != menuBarInterval else { return }
        menuBarInterval = seconds
        UserDefaults.standard.set(seconds, forKey: Self.menuBarIntervalKey)
        if viewers == 0 { update() }
    }

    private func update() {
        let metrics = (viewers > 0 ? enabledMetrics.subtracting(unshown) : [])
            .union(background.values.reduce(into: Set<Metric>()) { $0.formUnion($1) })
        let interval = viewers > 0 ? Self.interval : .seconds(menuBarInterval)
        let previous = reconcile
        let deliver: @MainActor @Sendable (MonitorSnapshot) -> Void = { [weak self] snapshot in
            self?.receive(snapshot)
        }
        // Changes are applied in order, so a quick open/close never races.
        reconcile = Task { [engine] in
            await previous?.value
            if metrics.isEmpty {
                await engine.stop()
            } else {
                await engine.start(metrics: metrics, interval: interval, deliver: deliver)
            }
        }
        if metrics.isEmpty {
            samplingSince = nil
        } else if samplingSince == nil {
            samplingSince = Date()
        }
        isSampling = !metrics.isEmpty
        if !isSampling {
            // Charts show one continuous stretch of time, never a hidden gap.
            latest.cpuHistory.removeAll()
            latest.memoryHistory.removeAll()
            latest.networkHistory.removeAll()
            latest.diskHistory.removeAll()
            latest.temperatureHistory.removeAll()
            latest.gpuHistory.removeAll()
            latest.historyRevision += 1
            if viewers > 0 { publish() }
        }
    }

    private func receive(_ snapshot: MonitorSnapshot) {
        // A round already in flight when sampling stopped is dropped.
        guard isSampling else { return }
        if let value = snapshot.cpu {
            latest.cpu = value
            latest.cpuHistory.append(value.total.total)
        }
        if let value = snapshot.memory {
            latest.memory = value
            latest.memoryHistory.append(value.usedFraction)
        }
        if let value = snapshot.disk {
            latest.disk = value
            latest.diskHistory.append(value.readBytesPerSecond + value.writeBytesPerSecond)
        }
        if let value = snapshot.network {
            latest.network = value
            if value.downloadBytesPerSecond != nil || value.uploadBytesPerSecond != nil {
                latest.networkHistory.append((value.downloadBytesPerSecond ?? 0) + (value.uploadBytesPerSecond ?? 0))
            }
        }
        if let value = snapshot.battery { latest.battery = value }
        if let value = snapshot.thermal {
            latest.thermal = value
            if let cpu = value.cpu { latest.temperatureHistory.append(cpu) }
        }
        if let value = snapshot.gpu {
            latest.gpu = value
            latest.gpuHistory.append(value.utilization)
        }
        if let value = snapshot.processes { latest.processes = DemoMode.isOn ? DemoMode.processes() : value }
        latest.historyRevision += 1
        if viewers > 0 { publish() }
        // `-debug.uptimeOffsetDays <n>` shows the restart advice of a longer uptime.
        let now = SystemUptime.uptime(at: snapshot.date).map {
            $0 + UserDefaults.standard.double(forKey: "debug.uptimeOffsetDays") * 86_400
        }
        // Set only when its text changes (minutes): a new value every round
        // redrew everything that shows the uptime, for the same text (1.0.32).
        if RestartTexts.duration(now) != RestartTexts.duration(uptime) { uptime = now }
        let advice = RestartAdvisor.advise(uptime: now, memory: latest.memory)
        if advice != restartAdvice { restartAdvice = advice }
        check(snapshot)
        for handler in roundHandlers.values { handler(snapshot) }
    }

    /// The observed values take the latest readings; only what changed is
    /// set, so views that show unchanged values are not recomputed.
    private func publish(force: Bool = false) {
        guard viewers > 0 || force else { return }
        defer { for handler in publishHandlers.values { handler() } }
        var empty: Set<Metric> = []
        if latest.cpu == nil { empty.insert(.cpu) }
        if latest.memory == nil { empty.insert(.memory) }
        if latest.network?.downloadBytesPerSecond == nil { empty.insert(.network) }
        if latest.gpu?.utilization == nil { empty.insert(.gpu) }
        if latest.thermal?.cpu == nil { empty.insert(.thermal) }
        if empty != blank { blank = empty }
        // `-debug.freezePanel YES` (measurements only): the panel keeps its
        // first values, to tell drawing cost from sampling cost.
        if Self.freezesPanel, cpu != nil, !force { return }
        if latest.cpu != cpu { cpu = latest.cpu }
        if latest.memory != memory { memory = latest.memory }
        if latest.disk != disk { disk = latest.disk }
        if latest.network != network { network = latest.network }
        if latest.battery != battery { battery = latest.battery }
        if latest.thermal != thermal { thermal = latest.thermal }
        if latest.gpu != gpu { gpu = latest.gpu }
        if latest.processes != processes { processes = latest.processes }
        guard latest.historyRevision != publishedHistoryRevision else { return }
        publishedHistoryRevision = latest.historyRevision
        cpuHistory = latest.cpuHistory
        memoryHistory = latest.memoryHistory
        networkHistory = latest.networkHistory
        diskHistory = latest.diskHistory
        temperatureHistory = latest.temperatureHistory
        gpuHistory = latest.gpuHistory
    }

    /// Range checks of the round: impossible values are logged (once per
    /// metric and hour, so a stuck sensor does not flood the log) and kept.
    private func check(_ snapshot: MonitorSnapshot) {
        let found = Plausibility.check(snapshot)
        let metrics = Set(found.map(\.metric))
        if metrics != suspicious { suspicious = metrics }
        for anomaly in found {
            let recent = anomalies.first { $0.anomaly.metric == anomaly.metric }
            guard recent.map({ snapshot.date.timeIntervalSince($0.date) > 3600 }) ?? true else { continue }
            Log.monitor.error(
                "Implausible \(anomaly.metric.rawValue, privacy: .public): \(anomaly.text, privacy: .public)")
            anomalies.insert((snapshot.date, anomaly), at: 0)
            if anomalies.count > 20 { anomalies.removeLast() }
        }
    }
}

/// The monitor as one feature: on, every value this Mac can measure is
/// available; which ones show (and so are measured while the page is
/// open) is the layout on the monitor page. Sampling still waits for a viewer.
@MainActor
final class MonitorSystemFeature: FeatureModule {
    private let metrics: Set<Metric>
    private let monitor: SystemMonitorModel

    init(metrics: Set<Metric>, monitor: SystemMonitorModel) {
        self.metrics = metrics
        self.monitor = monitor
    }

    func start() {
        for metric in metrics { monitor.enable(metric) }
        monitor.traffic.startBackground()
    }

    func stop() {
        for metric in metrics { monitor.disable(metric) }
        monitor.traffic.stopBackground()
    }

    /// What this Mac cannot measure is never enabled (`hardware`, read at
    /// launch): no GPU statistics, no sensors or no battery leave their card out.
    static func register(in registry: FeatureRegistry, monitor: SystemMonitorModel, hardware: HardwareCapabilities) {
        var metrics: Set<Metric> = [.cpu, .memory, .network, .disk, .processes]
        if hardware.hasGPUStatistics { metrics.insert(.gpu) }
        if hardware.hasThermalReadings { metrics.insert(.thermal) }
        if hardware.hasBattery { metrics.insert(.power) }
        registry.register(FeatureDescriptor(id: "monitor.system", category: .monitor)) {
            MonitorSystemFeature(metrics: metrics, monitor: monitor)
        }
        // Menu bar values and alerts (category menuBar) are registered by
        // AppDelegate: they need the status item and the screen state.
    }
}

/// What the process list's CPU column shows (chosen in its title menu).
enum ProcessCPUValue: String, CaseIterable {
    case now
    case total
}

/// What the process list's memory column shows.
enum ProcessMemoryValue: String, CaseIterable {
    case now
    case peak
}

/// Which rows the CPU and memory lists show.
enum ProcessKind: String, CaseIterable {
    case all
    case apps
    case background
}
