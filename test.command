#!/bin/zsh
set -euo pipefail
cd -- "${0:A:h}"
umask 077
mkdir -p .build
if [[ ! -f .build/Icon.png || Tools/Icon.swift -nt .build/Icon.png ]]; then
    swift Tools/Icon.swift
fi
flags=(-swift-version 5 -target "$(uname -m)-apple-macos14.0")
swiftc "${flags[@]}" Sources/Traffic.swift Tests/TrafficTests.swift -o .build/TrafficTests
.build/TrafficTests
swiftc "${flags[@]}" Sources/{Profile,Traffic}.swift Tests/ProfileTests.swift -o .build/ProfileTests
.build/ProfileTests
sources=(Sources/*.swift)
swiftc "${flags[@]}" "${(@)sources:#Sources/App.swift}" Tests/Interface.swift -o .build/Interface
.build/Interface -AppleLanguages "(en)"
.build/Interface -AppleLanguages "(zh-Hans)"
