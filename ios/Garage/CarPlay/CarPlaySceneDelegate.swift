import CarPlay
import SwiftUI
import UIKit
import GarageCore

/// The CarPlay screen: a tab bar with the care list and live drive data.
/// It reads the same `AppServices` the phone UI uses, so both always agree.
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate, CPTabBarTemplateDelegate {
    private var interfaceController: CPInterfaceController?
    /// One gauge screen and what each of its dials currently shows, so only dials that changed are redrawn.
    private struct GaugeGrid {
        let screen: CarPlayGauge.Screen
        let template: CPGridTemplate
        var buttons: [CPGridButton]
        var shown: [CarPlayGauge]
    }
    private var gaugeGrids: [GaugeGrid] = []
    private var tick = 0
    /// What the last 30 seconds of CarPlay refreshing did, for the connection log.
    private var windowStart = Date()
    private var gridPushes = 0
    private var dialsPushed = 0
    /// Set when a tab is opened, so its dials are redrawn even if their values haven't changed.
    private var redrawAll = false
    private var codesTemplate: CPListTemplate?
    /// Drive alerts already queued this session, so each problem interrupts the driver once.
    private var presentedAlerts: Set<String> = []
    /// Everything that wants a full-screen pop-up (alerts, trip summary, reminders) waits here,
    /// so two arriving together can't collide: CarPlay shows one at a time.
    private struct Modal {
        let title: String
        let message: String
        /// Set for a trip summary, which counts as shown only once it is on screen.
        var summary: TripSummary?
    }
    /// Trip summaries already waiting or on screen, so the timer doesn't queue one twice.
    private var queuedSummaryIDs: Set<UUID> = []
    private var modalQueue: [Modal] = []
    private var isShowingModal = false
    private var refreshTimer: Timer?

    func templateApplicationScene(
        _ scene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        self.interfaceController = interfaceController
        Task { @MainActor in
            await self.start()
        }
    }

    func templateApplicationScene(
        _ scene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        refreshTimer?.invalidate()
        refreshTimer = nil
        self.interfaceController = nil
        gaugeGrids = []
        codesTemplate = nil
        presentedAlerts = []
        modalQueue = []
        queuedSummaryIDs = []
        isShowingModal = false
    }

    // MARK: Building the screens

    @MainActor
    private func start() async {
        guard let services = AppServices.shared else {
            show([messageTemplate("Open Garage on your iPhone to finish setup.")])
            return
        }
        if !services.store.hasLoaded { await services.store.refresh() }

        let care = careTemplate(services)
        gaugeGrids = CarPlayGauge.Screen.allCases.map { makeGaugeGrid($0, services) }
        let codes = makeCodesTemplate(services)
        codesTemplate = codes
        show([care] + gaugeGrids.map(\.template) + [codes])
        services.trips.closeIdleTrip()
        // Showing up on CarPlay means the driver is in the car.
        services.obd.allowAutoConnect()
        if services.store.hasLoaded { services.obd.autoConnect() }
        collectModals(services)
        presentNextModal()

        // CarPlay templates don't observe anything, so refresh on a timer: the dials twice
        // a second (only the ones that changed), everything else every 2 seconds.
        refreshTimer?.invalidate()
        tick = 0
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.refreshGauges(services)
                self.tick += 1
                // Every 30 s, in case the car wasn't ready the first time or the link dropped.
                if self.tick % 60 == 0 {
                    DiagnosticsLog.shared.carPlayRefresh(
                        seconds: Int(Date().timeIntervalSince(self.windowStart)),
                        pushes: self.gridPushes, dials: self.dialsPushed, dataAge: services.obd.dataAge)
                    self.windowStart = Date()
                    self.gridPushes = 0
                    self.dialsPushed = 0
                    if services.store.hasLoaded { services.obd.autoConnect() }
                }
                guard self.tick % 4 == 0 else { return }
                self.refreshCodes(services)
                services.trips.closeIdleTrip()
                self.collectModals(services)
                self.presentNextModal()
            }
        }
    }

    private func show(_ templates: [CPTemplate]) {
        // CarPlay sets how many tabs an app may have, and going over it is a crash.
        let root: CPTemplate
        if templates.count == 1 {
            root = templates[0]
        } else {
            let bar = CPTabBarTemplate(templates: Array(templates.prefix(CPTabBarTemplate.maximumTabCount)))
            bar.delegate = self
            root = bar
        }
        interfaceController?.setRootTemplate(root, animated: false, completion: nil)
    }

    /// Every number from one trip, opened from the trip summary's Trip Log button.
    private func tripLogTemplate(_ summary: TripSummary) -> CPInformationTemplate {
        CPInformationTemplate(title: "\(summary.vehicleName) · Trip Complete", layout: .twoColumn,
                              items: summary.details().map { CPInformationItem(title: $0.label, detail: $0.value) },
                              actions: [])
    }

    private func messageTemplate(_ text: String) -> CPInformationTemplate {
        CPInformationTemplate(title: "Garage", layout: .leading, items: [CPInformationItem(title: nil, detail: text)], actions: [])
    }

    @MainActor
    private func careTemplate(_ services: AppServices) -> CPListTemplate {
        let items: [CPListItem]
        if let vehicle = services.trips.vehicle {
            let codeRows: [CPListItem] = services.store.openCodes(for: vehicle).map { code in
                let row = CPListItem(text: "Check engine: \(code)", detailText: TroubleCodes.info(for: code).title)
                row.setImage(rowIcon("exclamationmark.triangle.fill", Theme.statusOverdue))
                return row
            }
            let statuses = services.store.status(for: vehicle)
                .sorted { Self.rank($0.status) < Self.rank($1.status) }
            items = codeRows + statuses.prefix(12).map { status in
                // Overdue rows already say "Overdue by …", so don't repeat the label.
                let detail = status.status == .overdue ? status.detailText : "\(status.status.label) · \(status.detailText)"
                let row = CPListItem(text: status.type.name, detailText: detail)
                row.setImage(rowIcon(status.type.symbolName, status.status.color))
                return row
            }
        } else {
            items = []
        }
        let list = CPListTemplate(title: "Care", sections: [CPListSection(items: items)])
        list.tabTitle = "Care"
        list.tabImage = UIImage(systemName: "wrench.adjustable")
        list.emptyViewTitleVariants = ["No vehicle yet"]
        list.emptyViewSubtitleVariants = ["Add one in the Garage app."]
        return list
    }

    @MainActor
    private func rowIcon(_ symbolName: String, _ color: Color) -> UIImage? {
        let scale = interfaceController?.carTraitCollection.displayScale ?? 2
        return RowIcon.make(symbolName, color: color, scale: max(scale, 1))
    }

    private static func rank(_ status: DueStatus) -> Int {
        switch status {
        case .overdue: 0
        case .dueSoon: 1
        case .unscheduled: 2
        case .ok: 3
        }
    }

    @MainActor
    private func makeGaugeGrid(_ screen: CarPlayGauge.Screen, _ services: AppServices) -> GaugeGrid {
        let shown = gauges(screen, services)
        let buttons = shown.map(button)
        // In a tab bar, a grid's title is the tab's label, so it must stay the screen's name.
        let template = CPGridTemplate(title: screen.title, gridButtons: buttons)
        template.tabTitle = screen.title
        template.tabImage = UIImage(systemName: screen == .engine ? "engine.combustion" : "gauge.with.dots.needle.67percent")
        return GaugeGrid(screen: screen, template: template, buttons: buttons, shown: shown)
    }

    @MainActor
    private func refreshGauges(_ services: AppServices) {
        for slot in gaugeGrids.indices {
            let current = gauges(gaugeGrids[slot].screen, services)
            let changed = redrawAll ? Array(current.indices)
                : current.indices.filter { current[$0] != gaugeGrids[slot].shown[$0] }
            guard !changed.isEmpty else { continue }
            gaugeGrids[slot].shown = current
            // Replace the whole set instead of editing dials one by one: if the car screen ignores
            // single-dial edits, this still reaches it.
            gaugeGrids[slot].buttons = current.map(button)
            gaugeGrids[slot].template.updateGridButtons(gaugeGrids[slot].buttons)
            gridPushes += 1
            dialsPushed += changed.count
        }
        redrawAll = false
    }

    @MainActor
    private func gauges(_ screen: CarPlayGauge.Screen, _ services: AppServices) -> [CarPlayGauge] {
        let obd = services.obd
        let connected = if case .connected = obd.state { true } else { false }
        let hot = obd.alerts.contains { $0.kind == .coolantHot }
        let trip = services.trips.progress.map {
            (miles: $0.distanceMiles, seconds: $0.lastUpdate.timeIntervalSince($0.startedAt))
        }
        var gauges = screen.kinds.map { kind in
            CarPlayGauge.make(kind, raw: CarPlayGauge.raw(kind, reading: { connected ? obd.value($0) : nil }, trip: trip),
                              coolantHot: hot)
        }
        // A grid has no title of its own, so the first label carries the connection status.
        if !connected {
            gauges[0].title = obd.state == .connecting ? "Connecting…" : "Not Connected"
        } else if let age = obd.dataAge, age >= 5 {
            // The truck has gone quiet: say for how long, in steps of 5 s so the label isn't redrawn every tick.
            gauges[0].title = "No Data \(Int(age) / 5 * 5)s"
        }
        return gauges
    }

    private func button(_ gauge: CarPlayGauge) -> CPGridButton {
        // The dials are for reading; tapping one does nothing.
        CPGridButton(titleVariants: gauge.titleVariants, image: gaugeImage(gauge), handler: nil)
    }

    private func gaugeImage(_ gauge: CarPlayGauge) -> UIImage {
        var size = CGSize(width: 80, height: 80)
        if #available(iOS 26.0, *) { size = CPGridTemplate.maximumGridButtonImageSize }
        let scale = interfaceController?.carTraitCollection.displayScale ?? 2
        return GaugeImage.adaptive(gauge, size: size, scale: max(scale, 1))
    }

    // MARK: Trouble codes

    @MainActor
    private func makeCodesTemplate(_ services: AppServices) -> CPListTemplate {
        let template = CPListTemplate(title: "Codes", sections: codeSections(services))
        template.tabTitle = "Codes"
        template.tabImage = UIImage(systemName: "exclamationmark.triangle")
        template.emptyViewTitleVariants = ["No trouble codes"]
        template.emptyViewSubtitleVariants = ["The car isn't reporting any."]
        return template
    }

    @MainActor
    private func refreshCodes(_ services: AppServices) {
        codesTemplate?.updateSections(codeSections(services))
    }

    @MainActor
    private func codeSections(_ services: AppServices) -> [CPListSection] {
        guard case .connected = services.obd.state else {
            let row = CPListItem(text: "Adapter not connected", detailText: "Start a drive on your iPhone to read codes.")
            return [CPListSection(items: [row])]
        }
        guard services.obd.hasReadCodes else {
            return [CPListSection(items: [CPListItem(text: "Reading codes…", detailText: nil)])]
        }
        let rows = services.obd.troubleCodes.map { code -> CPListItem in
            let info = TroubleCodes.info(for: code)
            let row = CPListItem(text: code, detailText: info.title)
            row.handler = { [weak self] _, completion in
                self?.showCodeDetail(info)
                completion()
            }
            return row
        }
        return [CPListSection(items: rows)]
    }

    private func showCodeDetail(_ info: TroubleCodeInfo) {
        let detail = CPInformationTemplate(
            title: info.code,
            layout: .leading,
            items: [
                CPInformationItem(title: info.title, detail: info.explanation),
            ],
            actions: []
        )
        interfaceController?.pushTemplate(detail, animated: true, completion: nil)
    }

    // MARK: Pop-ups

    /// Gathers everything new that deserves a pop-up: drive alerts, the last trip's
    /// summary, and maintenance items that just turned overdue.
    @MainActor
    private func collectModals(_ services: AppServices) {
        // Drive problems. Once one clears, forget it, so it can alert again if it returns.
        let current = services.obd.alerts
        presentedAlerts.formIntersection(current.map(\.id))
        for alert in current where !presentedAlerts.contains(alert.id) {
            presentedAlerts.insert(alert.id)
            modalQueue.append(Modal(title: alert.title, message: alert.message))
        }

        // The last trip, once. The drive usually ends after CarPlay has gone, so this shows next connect.
        if let summary = CarPlayMemory.summaryToShow(), !queuedSummaryIDs.contains(summary.tripID) {
            queuedSummaryIDs.insert(summary.tripID)
            modalQueue.append(Modal(title: summary.title, message: summary.message, summary: summary))
        }

        // Maintenance that has just become overdue, not everything that is overdue.
        guard services.store.hasLoaded else { return }
        for vehicle in services.store.vehicles {
            let statuses = services.store.status(for: vehicle)
            let previous = CarPlayMemory.reminderMemory(for: vehicle.id)
            let names = ReminderAlerts.newlyOverdue(statuses, previous: previous)
            let memory = ReminderAlerts.memory(of: statuses)
            if memory != previous { CarPlayMemory.saveReminderMemory(memory, for: vehicle.id) }
            if !names.isEmpty {
                modalQueue.append(Modal(title: "Maintenance overdue", message: "\(vehicle.name): \(ReminderAlerts.message(for: names))"))
            }
        }
    }

    /// Shows the next waiting pop-up, if none is on screen. Dismissing one shows the next.
    @MainActor
    private func presentNextModal() {
        guard !isShowingModal, !modalQueue.isEmpty, let controller = interfaceController else { return }
        let next = modalQueue.removeFirst()
        isShowingModal = true

        let ok = CPAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.interfaceController?.dismissTemplate(animated: true) { _, _ in
                Task { @MainActor in
                    self?.isShowingModal = false
                    self?.presentNextModal()
                }
            }
        }
        let alert: CPAlertTemplate
        if let summary = next.summary {
            // Option C (Garage Design): the numbers as the headline, then Trip Log or Done.
            let log = CPAlertAction(title: "Trip Log", style: .default) { [weak self] _ in
                self?.interfaceController?.dismissTemplate(animated: true) { _, _ in
                    Task { @MainActor in
                        guard let self else { return }
                        self.interfaceController?.pushTemplate(self.tripLogTemplate(summary), animated: true, completion: nil)
                        self.isShowingModal = false
                    }
                }
            }
            let done = CPAlertAction(title: "Done", style: .cancel, handler: ok.handler)
            alert = CPAlertTemplate(titleVariants: ["\(summary.cardTitle) · \(summary.cardDetail())", summary.cardTitle],
                                    actions: [log, done])
        } else {
            // CPAlertTemplate has no separate body text, so the message rides in the title variants (longest first).
            alert = CPAlertTemplate(titleVariants: ["\(next.title). \(next.message)", next.title], actions: [ok])
        }
        controller.presentTemplate(alert, animated: true) { [weak self] success, _ in
            Task { @MainActor in
                if success {
                    if let summary = next.summary { CarPlayMemory.markShown(summary) }
                } else {
                    self?.isShowingModal = false
                    // Not shown, so let the next pass queue it again.
                    if let summary = next.summary { self?.queuedSummaryIDs.remove(summary.tripID) }
                }
            }
        }
    }
}

extension CarPlaySceneDelegate {
    func tabBarTemplate(_ tabBarTemplate: CPTabBarTemplate, didSelect selectedTemplate: CPTemplate) {
        Task { @MainActor in
            DiagnosticsLog.shared.note("CarPlay tab: \(selectedTemplate.tabTitle ?? "?")")
            self.redrawAll = true
        }
    }
}
