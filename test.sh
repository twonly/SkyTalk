#!/bin/zsh
set -euo pipefail
setopt extendedglob
cd "${0:A:h}"
mkdir -p .build
swiftc -swift-version 6 -typecheck Sources/*.swift
lib=(Sources/*.swift~Sources/App.swift)
swiftc -swift-version 6 -parse-as-library -typecheck $lib Tests/MenuProbe.swift
swiftc -swift-version 6 -parse-as-library $lib Tests/Checks.swift Tests/Adapters.swift -o .build/checks
.build/checks
