import AppKit
import os

@Observable
final class ClipboardMonitor {
    private(set) var lastCleanedURL: String?
    private(set) var cleanCount = 0
    
    private var lastChangeCount: Int = 0
    private var monitorTask: Task<Void, Never>?
    private let logger = Logger(subsystem: "dev.sweet.diva.nutcracker", category: "ClipboardMonitor")
    
    var isEnabled = true {
        didSet {
            if isEnabled {
                start()
            } else {
                stop()
            }
        }
    }
    
    var filterListStore: FilterListStore?
    
    func start() {
        guard monitorTask == nil else { return }
        lastChangeCount = NSPasteboard.general.changeCount
        
        monitorTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(750))
                self?.pollClipboard()
            }
        }
        logger.info("Clipboard monitor started")
    }
    
    func stop() {
        monitorTask?.cancel()
        monitorTask = nil
        logger.info("Clipboard monitor stopped")
    }
    
    private func pollClipboard() {
        let pasteboard = NSPasteboard.general
        let currentCount = pasteboard.changeCount
        
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount
        
        guard isEnabled else { return }
        guard let rules = filterListStore?.rules, !rules.isEmpty else { return }

        cleanClipboard(pasteboard, using: URLCleaner(rules: rules))
    }

    func cleanClipboard(_ pasteboard: NSPasteboard, using cleaner: URLCleaner) {
        let string = pasteboard.string(forType: .string)
        let html = pasteboard.string(forType: .html)
        let cleaned = string.flatMap { cleaner.clean($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        let cleanedHTML = html.flatMap { cleaner.cleanHTML($0) }
        guard let cleanedURL = cleaned ?? cleanedHTML?.lastCleanedURL else { return }

        pasteboard.clearContents()
        if let text = cleaned ?? string {
            pasteboard.setString(text, forType: .string)
        }
        if let html = cleanedHTML?.html ?? html {
            pasteboard.setString(html, forType: .html)
        }
        // The change count, not the text, identifies our own write: a new copy
        // can have identical plain text but different HTML tracking parameters.
        lastChangeCount = pasteboard.changeCount

        lastCleanedURL = cleanedURL
        cleanCount += 1
        logger.info("Cleaned clipboard URL: \(cleanedURL)")
    }
}
