import Cocoa
import ApplicationServices
import ServiceManagement

// Inspect only the selected YouTube document in a recognized browser.
// No browser extension, network access, screen capture, or synthetic mouse input.
typealias Element = AXUIElement

enum Browser: String {
    case chrome = "com.google.Chrome"
    case brave = "com.brave.Browser"
    case edge = "com.microsoft.edgemac"
    case safari = "com.apple.Safari"
    case firefox = "org.mozilla.firefox"

    var chromium: Bool { self == .chrome || self == .brave || self == .edge }
}

func attribute(_ e: Element, _ key: String) -> CFTypeRef? {
    var object: CFTypeRef?
    guard AXUIElementCopyAttributeValue(e, key as CFString, &object) == .success else { return nil }
    return object
}
func element(_ e: Element, _ key: String) -> Element? {
    guard let o = attribute(e, key), CFGetTypeID(o) == AXUIElementGetTypeID() else { return nil }
    return (o as! Element)
}
func string(_ e: Element, _ key: String) -> String {
    attribute(e, key) as? String ?? ""
}
func address(_ e: Element) -> URL? {
    for key in ["AXURL", "AXDocument"] {
        let raw = attribute(e, key)
        if let url = raw as? URL { return url }
        if let value = raw as? String, !value.isEmpty, let url = URL(string:value) { return url }
    }
    return nil
}
func youtube(_ url: URL) -> Bool {
    guard url.scheme == "https", let host = url.host,
          ["www.youtube.com","youtube.com","m.youtube.com","music.youtube.com"].contains(host.lowercased())
        else { return false }
    return url.path == "/watch" || url.path.hasPrefix("/embed/") || url.path.hasPrefix("/live/")
}
func rect(_ e: Element) -> CGRect? {
    guard let pos = attribute(e,"AXPosition"), let size = attribute(e,"AXSize"),
          CFGetTypeID(pos) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
    var p = CGPoint.zero, s = CGSize.zero
    guard AXValueGetValue(pos as! AXValue, .cgPoint, &p),
          AXValueGetValue(size as! AXValue, .cgSize, &s), s.width > 1, s.height > 1 else { return nil }
    return CGRect(origin:p,size:s)
}
struct Node {
    let item: Element
    let role, title, desc, id: String
    let classes: [String]
    var labels: [String] { [title,desc].map { $0.lowercased().trimmingCharacters(in:.whitespacesAndNewlines) } }
    init(_ item: Element) {
        self.item = item
        var list: CFArray?
        let keys = ["AXRole","AXTitle","AXDescription","AXDOMIdentifier","AXDOMClassList"]
        AXUIElementCopyMultipleAttributeValues(item, keys as CFArray, [], &list)
        let values = (list as? [Any]) ?? []
        func val(_ i: Int) -> String { values.count > i ? values[i] as? String ?? "" : "" }
        role = val(0); title = val(1); desc = val(2); id = val(3)
        classes = values.count > 4 ? values[4] as? [String] ?? [] : []
    }
    var player: Bool {
        id == "movie_player" || classes.contains("html5-video-player") ||
        labels.contains(where: { ["youtube video player","lecteur vidéo youtube","مشغّل فيديو youtube","مشغل فيديو youtube"].contains($0) })
    }
    var knownSkip: Bool {
        classes.contains { ["ytp-skip-ad-button","ytp-skip-ad-button-modern","ytp-ad-skip-button","ytp-ad-skip-button-modern"].contains($0) }
        || id.hasPrefix("skip-button:")
    }
    var skip: Bool {
        guard role == "AXButton" else { return false }
        let names = labels.filter { !$0.isEmpty }
        let exact = ["skip","skip ad","skip ads","ignorer","ignorer l'annonce","ignorer l’annonce","passer l'annonce","passer l’annonce","passer les annonces","ignorer les annonces","تخطي","تخطّي","تخطي الإعلان","تخطّي الإعلان","تخطي الإعلانات","saltar","saltar anuncio","omitir anuncio","omitir anuncios"]
        return !names.isEmpty && names.allSatisfy { exact.contains($0) }
    }
    var timeline: Bool {
        role == "AXSlider" && (classes.contains("ytp-progress-bar") ||
          labels.contains { ["seek slider","barre de lecture","barre de progression","شريط التقديم","شريط التمرير","barra de reproducción"].contains($0) })
    }
    #if TESTS
    init(_ role: String, _ title: String, desc: String = "", classes: [String] = []) {
        item = AXUIElementCreateSystemWide()
        self.role = role; self.title = title; self.desc = desc; self.classes = classes; id = ""
    }
    #endif
}

// Traverse only bounded sections of the accessibility tree, pruning toolbars,
// links, other frames and text. Cache only the active document and player.
func walk(_ root: Element, limit: Int, throughTabGroups: Bool = false, visit: (Node) -> Bool) -> Element? {
    var stack = [(root,0)]
    var count = 0
    while let (item,depth) = stack.popLast(), count < limit {
        count += 1
        let n = Node(item)
        if visit(n) { return item }
        if depth > 18 || ["AXButton","AXStaticText","AXLink","AXSlider","AXImage","AXTextField","AXToolbar","AXMenu","AXMenuBar","AXList","AXOutline","AXTable"].contains(n.role) { continue }
        // Safari places the active document below an AXTabGroup.
        if n.role == "AXTabGroup" && !throughTabGroups { continue }
        if depth > 0 && n.role == "AXWebArea" { continue }
        var raw: CFArray?
        guard AXUIElementCopyAttributeValues(item, "AXChildren" as CFString, 0, 48, &raw) == .success,
              let children = raw as? [Element] else { continue }
        for child in children.reversed() { stack.append((child,depth+1)) }
    }
    return nil
}
struct PlayerState {
    var button: Element?
    var sponsored = false, adInfo = false, overlay = false, locked = false
    var enabledTimeline = false, playing = false, known = false
    var progress: Double?
    var buttons = 0, matches = 0
    var ad: Bool { sponsored || adInfo || overlay || locked }
    // Button text by itself is ambiguous. When the browser omits DOM
    // metadata, require a second independent indicator inside this player.
    var eligible: Bool {
        guard matches == 1, !enabledTimeline else { return false }
        return (known && (adInfo || sponsored || locked || overlay)) ||
               (adInfo && (sponsored || locked || overlay)) ||
               (locked && (sponsored || overlay))
    }
    func ready(background: Bool) -> Bool {
        eligible && (!background || playing)
    }
    init() {}
    init(_ player: Element) {
        _ = walk(player, limit: 145) { n in
            let enabled = n.timeline ? attribute(n.item,"AXEnabled") as? Bool : nil
            if enabled == true { progress = (attribute(n.item,"AXValue") as? NSNumber)?.doubleValue }
            include(n, enabled:enabled)
            return false
        }
    }
    mutating func include(_ n: Node, enabled: Bool? = nil) {
        if n.role == "AXButton" {
            buttons += 1
            if n.skip { button = n.item; known = n.knownSkip; matches += 1 }
            if n.labels.contains(where: { $0.hasPrefix("pause") || $0.hasPrefix("إيقاف مؤقت") || $0.hasPrefix("pausa") }) { playing = true }
            if n.labels.contains(where: { ["my ad centre","my ad center","mon centre d'annonces","mon centre d’annonces","mes préférences publicitaires","مركز إدارة الإعلانات","mi centro de anuncios"].contains($0) }) { adInfo = true }
        }
        if n.classes.contains(where: { ["ytp-ad-player-overlay-layout","ytp-ad-badge","ad-showing","ad-interrupting"].contains($0) }) { overlay = true }
        if n.labels.contains(where: { ["sponsored","sponsorisé","إعلان مموّل","برعاية","patrocinado"].contains($0) }) { sponsored = true }
        if n.timeline, let enabled = enabled {
            if enabled {
                enabledTimeline = true
            } else { locked = true }
        }
    }
}

func actionable(_ button: Element, in player: Element, area: Element) -> Bool {
    guard (attribute(button,"AXEnabled") as? Bool) == true,
          (attribute(button,"AXHidden") as? Bool) != true,
          let box = rect(button), let bounds = rect(player), let visible = rect(area) else {return false}
    let center = CGPoint(x:box.midX,y:box.midY)
    return bounds.contains(center) && visible.contains(center)
}
final class Audit {
    // One optional local test log. No page titles, URLs or accessibility text.
    static let root = Bundle.main.bundleURL.deletingLastPathComponent()
    static let flag = root.appendingPathComponent("Diagnostics.enabled")
    static let log = root.appendingPathComponent("Verification.log")
    static let lock = NSLock()
    static func note(_ message: String) {
        lock.lock(); defer { lock.unlock() }
        guard FileManager.default.fileExists(atPath:flag.path) else { return }
        let row = String(format:"%.3f ",Date().timeIntervalSince1970) + message + "\n"
        let previous = (try? String(contentsOf:log,encoding:.utf8)) ?? ""
        try? (String(previous.suffix(24000)) + row).write(to:log,atomically:true,encoding:.utf8)
    }
    // Sample only during opt-in tests. Never log coordinates or app identities.
    static func probe(front: pid_t) -> (() -> Void)? {
        guard FileManager.default.fileExists(atPath:flag.path) else {return nil}
        let cursor = NSEvent.mouseLocation
        func check(_ when: String) {
            let stable = NSWorkspace.shared.frontmostApplication?.processIdentifier == front
            note("\(when) focusUnchanged=\(stable) cursorUnchanged=\(cursor == NSEvent.mouseLocation)")
        }
        return {
            check("After press")
            DispatchQueue.main.asyncAfter(deadline:.now()+1) {check("After 1s")}
        }
    }
}

final class Watcher {
    var document: Element?, player: Element?, window: Element?
    var pid: pid_t = -1
    var activeURL: URL?
    var lastDiscovery = 0.0, lastPress = 0.0, lastLookup = 0.0
    var awaiting = false
    var priorPosition: Double?
    var attempts = 0, confirmed = 0, total = 0
    var previousState = ""
    var lastEvent = "No presses yet"
    var cancellation: () -> Bool = { false }
    private var wakeAttempts = 0
    private var nextWakeAttempt = 0.0

    func didWake() {
        // Keep the verified background identity and press limit, but recheck the tree.
        lastDiscovery = 0; lastLookup = 0
        awaiting = false; priorPosition = nil
        wakeAttempts = 3; nextWakeAttempt = 0
    }
    func takeWakeAttempt(at now: Double) -> Bool {
        guard wakeAttempts > 0, now >= nextWakeAttempt else {return false}
        wakeAttempts -= 1; nextWakeAttempt = now + 3
        return true
    }
    func reset() {
        document = nil; window = nil; player = nil; activeURL = nil
        awaiting = false; priorPosition = nil; attempts = 0; lastDiscovery = 0; lastLookup = 0
    }
    func status(_ text: String) -> String {
        if text != previousState { Audit.note(text); previousState = text }
        return text
    }
    func scan(_ target: pid_t, browser: Browser?, front: pid_t) -> String {
        let now = ProcessInfo.processInfo.systemUptime
        guard !cancellation() else {reset(); return status("Paused")}
        guard let browser = browser, target > 0, front > 0 else {reset(); return status("Waiting for a browser")}
        let background = target != front
        // Never discover another window, tab or player while in the background.
        if background && (pid != target || window == nil || document == nil || player == nil) {
            reset(); return status("Waiting for a foreground YouTube player")
        }
        let app = AXUIElementCreateApplication(target)
        AXUIElementSetMessagingTimeout(app,0.35)
        let changed = pid != target
        if changed {pid = target; reset()}
        let reconnect = takeWakeAttempt(at:now)
        if browser.chromium && (changed || reconnect) {
            AXUIElementSetAttributeValue(app,"AXEnhancedUserInterface" as CFString,kCFBooleanTrue)
        }
        func selectedWindow() -> Element? {
            let w = background ? (element(app,"AXMainWindow") ?? element(app,"AXFocusedWindow"))
                               : (element(app,"AXFocusedWindow") ?? element(app,"AXMainWindow"))
            guard let w = w, (attribute(w,"AXMinimized") as? Bool) != true else {return nil}
            if background && (attribute(app,"AXHidden") as? Bool) != false {return nil}
            return w
        }
        guard let w = selectedWindow() else {reset(); return status("Waiting for a browser window")}
        if window == nil || !CFEqual(w,window!) {
            reset()
            if background {return status("Background window changed")}
            window = w
        }
        let windowURL = address(w)
        if let url = windowURL, url.scheme != nil, !youtube(url) {
            reset(); return status("Waiting for a YouTube video")
        }
        if background, let windowURL = windowURL, windowURL != activeURL {
            reset(); return status("Background tab changed")
        }
        if now - lastDiscovery > 2.5 || document == nil || (windowURL != nil && windowURL != activeURL) {
            guard now - lastLookup > 0.65 || lastLookup == 0 else {return previousState}
            lastLookup = now
            if browser == .firefox && (document == nil || reconnect) {
                // Gecko enables its web accessibility tree on an application role query.
                _ = attribute(app,"AXRole")
            }
            guard let area = walk(w,limit:115,throughTabGroups:!browser.chromium,visit: { $0.role == "AXWebArea" }) else {
                document = nil; player = nil; return status("Looking for the browser’s web view")
            }
            guard let url = address(area) ?? windowURL, youtube(url) else {
                document = nil; player = nil; return status("Waiting for a YouTube video")
            }
            if document == nil || !CFEqual(area,document!) || activeURL != url {
                if background {reset(); return status("Background document changed")}
                player = nil; awaiting = false; priorPosition = nil; attempts = 0
            }
            document = area; activeURL = url; lastDiscovery = now
            wakeAttempts = 0
        }
        // In the background the document itself must still expose the matching URL.
        guard let area = document, let url = activeURL,
              (address(area) ?? (background ? nil : windowURL)) == url else {
            reset(); return status("Changing tabs")
        }
        if player == nil {
            guard let p = walk(area,limit:185,visit: { $0.player }) else {return status("Looking for the YouTube player")}
            player = p
        }
        guard let p = player, Node(p).player else {player = nil; return status("Player changed")}
        let state = PlayerState(p)
        guard state.buttons > 0 else {player = nil; return status("Waiting for player controls")}
        let mode = "\(browser) \(background ? "background" : "foreground")"
        if awaiting && now - lastPress > 4 {
            awaiting = false; priorPosition = nil; lastEvent = "Press unconfirmed"
            Audit.note(lastEvent)
        }
        if let b = state.button {
            guard state.eligible else { return status("Skip found without ad indicators") }
            guard state.ready(background:background) else {return status("Waiting for playback")}
            guard attempts < 2 else {return status("Skip still visible after two presses")}
            guard now - lastPress > 1.15 else {return status("Waiting for YouTube to respond")}
            guard actionable(b, in:p, area:area) else {
                return status("Waiting for a visible, enabled Skip button")
            }
            // Recheck the active window, web document and player immediately
            // before the press. Never dispatch mouse or keyboard events.
            guard !cancellation(), NSWorkspace.shared.frontmostApplication?.processIdentifier == front,
                  let focused = selectedWindow(), CFEqual(w,focused),
                  let current = walk(w,limit:115,throughTabGroups:!browser.chromium,visit: { $0.role == "AXWebArea" }), CFEqual(area,current),
                  (address(area) ?? address(w)) == url, youtube(url), let currentPlayer = walk(area,limit:185,visit:{ $0.player }), CFEqual(p,currentPlayer) else {
                reset(); return status("Stopped because the tab changed")
            }
            let fresh = PlayerState(p)
            guard fresh.ready(background:background), let currentButton = fresh.button, CFEqual(b,currentButton),
                  actionable(b, in:p, area:area), (address(area) ?? address(w)) == url,
                  NSWorkspace.shared.frontmostApplication?.processIdentifier == front, !cancellation() else {
                return status("Skip changed before press")
            }
            attempts += 1; total += 1; lastPress = ProcessInfo.processInfo.systemUptime
            let probe = Audit.probe(front:front)
            let result = AXUIElementPerformAction(b,kAXPressAction as CFString)
            probe?()
            lastEvent = result == .success ? "Pressed Skip" : "Press returned \(result.rawValue)"
            Audit.note("\(mode) AXPress result=\(result.rawValue) press=\(total) enabled=true ad=true")
            awaiting = result == .success
            priorPosition = nil
            return status(lastEvent)
        }
        if state.ad {
            if now - lastPress > 1.5 && state.matches == 0 { attempts = 0 }
            return status("\(mode) · Ad detected · waiting for Skip")
        }
        attempts = 0
        if awaiting && state.enabledTimeline {
            if let position = state.progress {
                if let old = priorPosition, position > old, state.playing {
                    confirmed += 1; awaiting = false; priorPosition = nil
                    lastEvent = "Playback confirmed"
                    Audit.note("Verified: Skip gone, ad gone, timeline enabled and advancing. count=\(confirmed)")
                    return status(lastEvent)
                }
                priorPosition = position
            }
            return status("Skip cleared · checking playback")
        }
        return status("\(mode) · Watching the YouTube player")
    }
}

final class Delegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let queue = DispatchQueue(label:"local.skipbar.accessibility",qos:.userInitiated)
    private let watcher = Watcher()
    private let lock = NSLock()
    private var disabled = false
    private var lastBrowser: NSRunningApplication?
    private var busy = false
    private var trusted = false
    private var timer: Timer?
    private var bar: NSStatusItem!
    private var message = NSMenuItem(), count = NSMenuItem(), toggle = NSMenuItem(), settings = NSMenuItem()
    private var loginItem = NSMenuItem()
    private var loginError: String?
    private let loginService = SMAppService.mainApp
    private var iconPaused: Bool?
    private lazy var runningImage = SkipIcon.menu(paused:false)
    private lazy var pausedImage = SkipIcon.menu(paused:true)
    private var isPaused: Bool {lock.lock(); defer {lock.unlock()}; return disabled}

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        bar = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        let menu = NSMenu()
        func line(_ name:String,_ selector:Selector? = nil,_ shortcut:String = "") -> NSMenuItem {
            let m = NSMenuItem(title:name,action:selector,keyEquivalent:shortcut)
            m.target = self; menu.addItem(m); return m
        }
        menu.delegate = self
        message = line("Accessibility Required")
        count = line("Ads skipped: 0")
        menu.addItem(.separator())
        toggle = line("Pause automatic skipping",#selector(flip))
        settings = line("Open Accessibility Settings…",#selector(openSettings))
        loginItem = line("Launch at Login", #selector(toggleLogin))
        menu.addItem(.separator())
        _ = line("View on GitHub", #selector(openGitHub))
        let about = line("About SkipBar")
        let details = NSMenu(title:"About SkipBar")
        if let version = Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String {
            details.addItem(withTitle:"Version \(version)", action:nil, keyEquivalent:"")
        }
        about.submenu = details
        menu.addItem(.separator())
        _ = line("Quit SkipBar", #selector(quit), "q")
        bar.menu = menu
        watcher.cancellation = { [weak self] in self?.isPaused ?? true }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector:#selector(woke(_:)),
            name:NSWorkspace.didWakeNotification, object:nil)
        Audit.note("SkipBar started")
        tick()
        timer = Timer.scheduledTimer(withTimeInterval:0.32,repeats:true) { [weak self] _ in self?.tick() }
        timer?.tolerance = 0.04
    }
    @objc private func woke(_ notification: Notification) {
        queue.async { [weak self] in self?.watcher.didWake() }
    }
    private func updateMenu() {
        let paused = isPaused
        let status = !trusted ? "Accessibility Required" : paused ? "Paused" : "Enabled"
        guard message.title != status || iconPaused != paused else {return}
        message.title = status
        if iconPaused != paused {
            bar.button?.image = paused ? pausedImage : runningImage
            iconPaused = paused
        }
        bar.button?.toolTip = "SkipBar · \(status)"
        toggle.title = paused ? "Resume automatic skipping" : "Pause automatic skipping"
        settings.isHidden = trusted
    }

    func menuWillOpen(_ menu: NSMenu) {
        updateLoginItem()
    }

    private func updateLoginItem() {
        let status = loginService.status
        loginItem.title = "Launch at Login"
        loginItem.toolTip = nil
        switch status {
        case .enabled:
            loginItem.state = .on
        case .requiresApproval:
            loginItem.state = .mixed
            loginItem.title = "Launch at Login (Approval Required)"
            loginItem.toolTip = "Allow SkipBar in System Settings under Login Items."
        default:
            loginItem.state = .off
        }
        if let loginError {
            loginItem.title = "Launch at Login (Couldn’t Update)"
            loginItem.toolTip = loginError
        }
    }

    @objc private func toggleLogin() {
        loginError = nil
        do {
            switch loginService.status {
            case .enabled, .requiresApproval:
                try loginService.unregister()
            default:
                try loginService.register()
            }
        } catch {
            loginError = error.localizedDescription
        }
        updateLoginItem()
    }

    @objc private func openGitHub() {
        if let url = URL(string:"https://github.com/roykeyframe/SkipBar") {
            NSWorkspace.shared.open(url)
        }
    }

    func tick() {
        let access = AXIsProcessTrusted()
        if access != trusted { trusted = access; Audit.note("Accessibility granted=\(access)") }
        updateMenu()
        guard trusted, !isPaused else {lastBrowser = nil; return}
        if busy {return}
        let front = NSWorkspace.shared.frontmostApplication
        if Browser(rawValue:front?.bundleIdentifier ?? "") != nil {lastBrowser = front}
        if lastBrowser?.isTerminated == true || lastBrowser?.isHidden == true {lastBrowser = nil}
        let pid = lastBrowser?.processIdentifier ?? -1
        let browser = Browser(rawValue:lastBrowser?.bundleIdentifier ?? "")
        let frontPID = front?.processIdentifier ?? -1
        busy = true
        queue.async { [weak self] in
            guard let self = self else {return}
            _ = self.watcher.scan(pid, browser:browser, front:frontPID)
            let skipped = "Ads skipped: \(self.watcher.confirmed)"
            DispatchQueue.main.async {
                self.busy = false
                if self.count.title != skipped {self.count.title = skipped}
            }
        }
    }
    @objc func flip() { lock.lock(); disabled.toggle(); lock.unlock(); tick() }
    @objc func openSettings() {
        if let url = URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
    @objc func quit() {NSApp.terminate(nil)}
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool {
        // Let the status item open its own menu when clicked.
        false
    }
}

let app = NSApplication.shared
let delegate = Delegate()
app.delegate = delegate
app.run()

