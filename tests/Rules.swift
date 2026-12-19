func player(_ nodes: [Node], slider: String? = "Seek slider", enabled: Bool = false) -> PlayerState {
    var result = PlayerState()
    for n in nodes { result.include(n) }
    if let label = slider { result.include(Node("AXSlider", label), enabled:enabled) }
    return result
}
let skip = Node("AXButton","Skip")
let chrome = Node("AXButton","Skip",classes:["ytp-skip-ad-button"])
let info = Node("AXButton","My Ad Centre")
let badge = Node("AXStaticText","Sponsored")
precondition(player([chrome,info,badge]).eligible)
precondition(player([skip,info,badge]).eligible)
precondition(player([skip,info,badge],slider:nil).eligible)
precondition(player([chrome]).eligible)
precondition(!player([skip]).eligible)
precondition(!player([skip,info],slider:"Brightness").eligible)
precondition(!player([skip,badge],slider:"Volume").eligible)
precondition(!player([chrome,info,badge],enabled:true).eligible)
precondition(!player([skip,chrome,info,badge]).eligible)
precondition(!player([Node("AXLink","Skip"),info,badge]).eligible)
for bad in ["Skip in 5","Skip navigation","Skip intro","Shop now","تخطي ٣",""] {
    precondition(!player([Node("AXButton",bad,classes:["ytp-skip-ad-button"]),info,badge]).eligible)
}
precondition(!player([Node("AXButton","Skip",desc:"Skip in 3"),info,badge]).eligible)
precondition(!player([Node("AXButton","Skip",desc:"Open website"),info,badge]).eligible)
precondition(player([Node("AXButton","Ignorer"),Node("AXStaticText","Sponsorisé")],slider:"Barre de lecture").eligible)
precondition(player([Node("AXButton","تخطي"),info]).eligible)
print("PASS Chrome ad, countdowns, duplicates, unrelated controls, enabled timeline and translations")

precondition(Browser(rawValue:"com.google.Chrome") == .chrome)
precondition(Browser(rawValue:"org.mozilla.firefox") == .firefox)
precondition(Browser(rawValue:"com.apple.Safari") == .safari)
precondition(Browser(rawValue:"com.microsoft.edgemac") == .edge)
precondition(Browser(rawValue:"com.brave.Browser") == .brave)
precondition(Browser(rawValue:"com.google.Chrome.fake") == nil)
precondition(Browser.chrome.chromium && Browser.edge.chromium && Browser.brave.chromium)
precondition(!Browser.safari.chromium && !Browser.firefox.chromium)
precondition(Node("AXGroup","Lecteur vidéo YouTube").player)
print("PASS browser allowlist, Chromium AX setup and localized player")
let paused = player([chrome,info,badge])
let playing = player([chrome,info,badge,Node("AXButton","Pause (k)")])
precondition(paused.ready(background:false) && !paused.ready(background:true))
precondition(playing.ready(background:true) && playing.ready(background:false))
precondition(!player([skip,Node("AXButton","Pause (k)")]).ready(background:true))
print("PASS background playback gate and Chrome foreground behavior")

let waking = Watcher()
precondition(!waking.takeWakeAttempt(at:10))
waking.pid = 123
waking.lastLookup = 9; waking.lastDiscovery = 9
waking.attempts = 2; waking.confirmed = 5; waking.awaiting = true
waking.didWake()
precondition(waking.lastLookup == 0 && waking.lastDiscovery == 0 && !waking.awaiting)
precondition(waking.pid == 123 && waking.attempts == 2 && waking.confirmed == 5)
precondition(waking.scan(123,browser:.chrome,front:456) == "Waiting for a foreground YouTube player")
precondition(waking.takeWakeAttempt(at:10) && !waking.takeWakeAttempt(at:12))
precondition(waking.takeWakeAttempt(at:13) && waking.takeWakeAttempt(at:16))
precondition(!waking.takeWakeAttempt(at:100))
print("PASS wake revalidation, background guard, press limits and bounded retries")
