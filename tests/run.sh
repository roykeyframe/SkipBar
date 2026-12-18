#!/bin/zsh
set -eu
mkdir -p work/cache
sed '/^let app = NSApplication.shared/,$d' SkipBar.swift > work/main.swift
cat >> work/main.swift <<'SWIFT'
for url in ["https://www.youtube.com/watch?v=abc", "https://youtube.com/live/test", "https://music.youtube.com/watch?v=abc", "https://m.youtube.com/embed/abc"] {
    precondition(youtube(URL(string: url)!))
}
for url in ["https://www.youtube.com.evil.test/watch?v=abc", "http://youtube.com/watch?v=abc", "https://example.com/watch", "https://www.youtube.com/shorts/test", "https://www.youtube.com/"] {
    precondition(!youtube(URL(string:url)!))
}
print("PASS Chrome YouTube URL checks")
SWIFT
if [[ -f tests/Rules.swift ]]; then cat tests/Rules.swift >> work/main.swift; fi
xcrun swiftc -D TESTS -swift-version 5 -module-cache-path "$PWD/work/cache" -target "${ARCH:-$(uname -m)}-apple-macosx13.0" -framework Cocoa -framework ApplicationServices work/main.swift SkipIcon.swift -o work/rules
work/rules
grep -q 'withTimeInterval:0.32' SkipBar.swift
grep -q 'kAXPressAction' SkipBar.swift
