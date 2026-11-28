import AppKit
import Carbon.HIToolbox
import Foundation
import OSLog

@MainActor
final class SwitchEngine {
    struct Status: Equatable {
        let text: AppText
        let isError: Bool
    }

    private struct ApplicationIdentity: Equatable {
        let identifier: String?
        let processIdentifier: pid_t
    }

    private struct SwitchRequest {
        let application: ApplicationIdentity
        let applicationName: String
        let sourceID: String
        let generation: Int
        let startedAt: TimeInterval
    }

    private let store: RuleStore
    private let inputSources: any SwitchInputSources
    private let frontmostApplication: () -> NSRunningApplication?
    private let workspaceCenter: NotificationCenter
    private let statistics: SwitchStatistics
    private let ownBundleIdentifier: String
    private let logger = Logger(subsystem: "local.omnivorous.KeyLocale", category: "SwitchEngine")
    private let retryDelays: [TimeInterval] = [0, 0.08, 0.25, 0.7, 1.5, 3.0]

    private var activationObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var rulesObserver: NSObjectProtocol?
    private var sourceObserver: NSObjectProtocol?
    private var pollTimer: Timer?
    private var retryTimer: Timer?
    private var activeIdentity: ApplicationIdentity?
    private var attemptGate = SwitchAttemptGate()

    private(set) var lastExternalApplication: NSRunningApplication?
    private(set) var status = Status(text: "等待 App 切換", isError: false) {
        didSet {
            if status != oldValue {
                onStatusChange?(status)
            }
        }
    }

    var onStatusChange: ((Status) -> Void)?

    init(
        store: RuleStore,
        inputSources: any SwitchInputSources,
        statistics: SwitchStatistics,
        ownBundleIdentifier: String,
        frontmostApplication: @escaping () -> NSRunningApplication? = { NSWorkspace.shared.frontmostApplication },
        workspaceCenter: NotificationCenter = NSWorkspace.shared.notificationCenter
    ) {
        self.store = store
        self.inputSources = inputSources
        self.statistics = statistics
        self.ownBundleIdentifier = ownBundleIdentifier
        self.frontmostApplication = frontmostApplication
        self.workspaceCenter = workspaceCenter
    }

    func start() {
        guard activationObserver == nil else { return }
        let center = workspaceCenter
        activationObserver = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            MainActor.assumeIsolated {
                self?.observe(application: application, force: false)
            }
        }

        wakeObserver = center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reconcileFrontmost(force: false) }
        }

        rulesObserver = NotificationCenter.default.addObserver(
            forName: .keyLocaleRulesDidChange,
            object: store,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.reconcileFrontmost(force: true)
            }
        }

        sourceObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let source = self.inputSources.currentSourceID() ?? "unknown"
                let app = self.frontmostApplication()?.bundleIdentifier ?? "unknown"
                // This notification cannot distinguish a manual change from a system change.
                self.logger.info("輸入法變更通知 app=\(app, privacy: .public) source=\(source, privacy: .public)")
            }
        }

        // App activation notifications are primary; keep the watchdog for missed transitions.
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            MainActor.assumeIsolated {
                self.reconcileFrontmost(force: false)
            }
        }
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
        reconcileFrontmost(force: true)
    }

    func stop() {
        if let activationObserver {
            workspaceCenter.removeObserver(activationObserver)
        }
        if let wakeObserver {
            workspaceCenter.removeObserver(wakeObserver)
        }
        if let rulesObserver {
            NotificationCenter.default.removeObserver(rulesObserver)
        }
        if let sourceObserver {
            DistributedNotificationCenter.default().removeObserver(sourceObserver)
        }
        activationObserver = nil
        wakeObserver = nil
        rulesObserver = nil
        sourceObserver = nil
        pollTimer?.invalidate()
        pollTimer = nil
        cancelRetry()
        _ = attemptGate.begin()
        activeIdentity = nil
    }

    func applyRuleToFrontmost() {
        reconcileFrontmost(force: true)
    }

    private func reconcileFrontmost(force: Bool) {
        guard let application = frontmostApplication() else { return }
        observe(application: application, force: force)
    }

    private func observe(application: NSRunningApplication, force: Bool) {
        let identity = ApplicationIdentity(identifier: application.bundleIdentifier, processIdentifier: application.processIdentifier)
        guard force || identity != activeIdentity else { return }
        activeIdentity = identity
        cancelRetry()
        let currentGeneration = attemptGate.begin()
        // Track our own activation to distinguish a return to the last external app
        // from a duplicate notification, without replacing "the previous app".
        guard let identifier = identity.identifier, identifier != ownBundleIdentifier else { return }
        lastExternalApplication = application
        let applicationName = application.localizedName ?? identifier

        guard let rule = store.rule(for: identifier), rule.enabled else {
            status = Status(text: "\(applicationName)：未設定規則", isError: false)
            return
        }

        status = Status(text: "正在切換 \(applicationName)…", isError: false)
        scheduleAttempt(SwitchRequest(
            application: identity,
            applicationName: applicationName,
            sourceID: rule.inputSourceID,
            generation: currentGeneration,
            startedAt: ProcessInfo.processInfo.systemUptime
        ), attempt: 0)
    }

    private func cancelRetry() {
        retryTimer?.invalidate()
        retryTimer = nil
    }

    private func scheduleAttempt(_ request: SwitchRequest, attempt: Int) {
        guard attempt < retryDelays.count, attemptGate.allows(request.generation) else { return }
        // Match the original deadlines relative to activation, not to the last attempt.
        let remaining = max(0, request.startedAt + retryDelays[attempt] - ProcessInfo.processInfo.systemUptime)
        let timer = Timer(fire: Date(timeIntervalSinceNow: remaining), interval: 0, repeats: false) { [weak self] timer in
            let timerID = ObjectIdentifier(timer)
            MainActor.assumeIsolated {
                guard let self, let pending = self.retryTimer, ObjectIdentifier(pending) == timerID else { return }
                self.retryTimer = nil
                self.performAttempt(request, attempt: attempt)
            }
        }
        retryTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func performAttempt(_ request: SwitchRequest, attempt: Int) {
        let expectedGeneration = request.generation
        guard attemptGate.allows(expectedGeneration) else { return }
        guard let applicationIdentifier = request.application.identifier,
              let frontmost = frontmostApplication(),
              frontmost.processIdentifier == request.application.processIdentifier,
              frontmost.bundleIdentifier == applicationIdentifier else {
            // Activation can be announced before the target can receive key events.
            scheduleAttempt(request, attempt: attempt + 1)
            return
        }

        let applicationName = request.applicationName
        let sourceID = request.sourceID
        let before = inputSources.currentSourceID()
        if before == sourceID {
            attemptGate.complete(expectedGeneration)
            let sourceName = inputSources.enabledSources().first(where: { $0.id == sourceID })?.name ?? sourceID
            status = Status(text: "\(applicationName) → \(sourceName)", isError: false)
            return
        }

        let result = inputSources.selectStatus(sourceID: sourceID)
        let after = inputSources.currentSourceID()
        logger.notice("切換驗證 app=\(applicationIdentifier, privacy: .public) generation=\(expectedGeneration) attempt=\(attempt + 1) delay=\(self.retryDelays[attempt]) before=\(before ?? "unknown", privacy: .public) target=\(sourceID, privacy: .public) after=\(after ?? "unknown", privacy: .public) result=\(result)")
        let verified = result == 0 && after == sourceID
        if verified {
            // Once verified, queued retries must not undo a user's manual choice.
            attemptGate.complete(expectedGeneration)
            statistics.recordAutomaticSwitch()
            let sourceName = inputSources.enabledSources().first(where: { $0.id == sourceID })?.name ?? sourceID
            status = Status(text: "\(applicationName) → \(sourceName)", isError: false)
            logger.debug("已切換 \(applicationIdentifier, privacy: .public)，第 \(attempt + 1) 次嘗試")
        } else if attempt == retryDelays.count - 1 {
            attemptGate.complete(expectedGeneration)
            status = Status(text: "\(applicationName)：切換失敗", isError: true)
            logger.error("切換失敗 \(applicationIdentifier, privacy: .public) → \(sourceID, privacy: .public)")
        } else {
            scheduleAttempt(request, attempt: attempt + 1)
        }
    }
}
