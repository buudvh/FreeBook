#!/usr/bin/env bash
set -euo pipefail
cd Scripts/ci/donglao_bench; mkdir -p out; cp speed.swift main.swift; swiftc -O main.swift -o speed
for f in 2-ban-1.3.1409 3-ban-1.3.1418; do ./speed wav/$f.wav out/$f; done; ls -l out
