#!/bin/bash
#
# Copyright 2026 Adobe. All rights reserved.
# This file is licensed to you under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License. You may obtain a copy
# of the License at http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software distributed under
# the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR REPRESENTATIONS
# OF ANY KIND, either express or implied. See the License for the specific language
# governing permissions and limitations under the License.
#
# Guards the test setup:
#   1. The shipped package (Package.swift) never depends on AEPTestUtils or exposes test targets.
#   2. SDK sources never import test-only modules.
#   3. Every test/mock source file is a member of the SPM test project (and every member exists).
#   4. The framework project (release XCFramework) compiles exactly the files SwiftPM compiles.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PBXPROJ="TestApps/AEPUserProfileSPMTests/AEPUserProfileSPMTests.xcodeproj/project.pbxproj"
FAILED=0
fail() { echo "error: $*"; FAILED=1; }

echo "== 1. Package.swift must not reference test utilities"
DUMP="$(swift package dump-package)"
if echo "$DUMP" | grep -qiE 'testutils|"Mocks"|AEP[A-Za-z]*Mocks'; then
  fail "Package.swift references AEPTestUtils or mock targets"
fi
PRODUCTS="$(echo "$DUMP" | python3 -c 'import json,sys; print(" ".join(sorted(p["name"] for p in json.load(sys.stdin)["products"])))')"
if [ "$PRODUCTS" != "AEPUserProfile" ]; then
  fail "unexpected products: $PRODUCTS"
fi
for leftover in AEPUserProfile.podspec Podfile Podfile.lock AEPUserProfile.xcworkspace; do
  [ -e "$leftover" ] && fail "$leftover must not exist (CocoaPods is no longer supported)"
done

echo "== 2. SDK sources must not import test-only modules"
if grep -rnE '^\s*(@testable\s+)?import\s+(XCTest|AEPTestUtils|AEP[A-Za-z]*Mocks)\b' AEPUserProfile/Sources; then
  fail "SDK sources import a test-only module"
fi

echo "== 3. Test project membership"
plutil -convert json -o - "$PBXPROJ" | python3 -c '
import json, os, sys, glob
objs = json.load(sys.stdin)["objects"]
bad = 0
members = set()
for v in objs.values():
    if v.get("isa") != "PBXFileSystemSynchronizedRootGroup":
        continue
    base = os.path.normpath(os.path.join("TestApps/AEPUserProfileSPMTests", v.get("path", "")))
    excluded = set()
    for e in v.get("exceptions", []):
        excluded.update(objs[e].get("membershipExceptions", []))
    if not os.path.isdir(base):
        print("error: synchronized folder missing:", base); bad = 1; continue
    for f in glob.glob(os.path.join(base, "**", "*"), recursive=True):
        rel = os.path.relpath(f, base)
        if os.path.isfile(f) and rel not in excluded:
            members.add(os.path.normpath(f))
# Synchronized folders follow the filesystem, so drift shows up as a test source that
# lives outside the synchronized roots (a new or moved folder would never be compiled).
skip = ("build/", ".build/", ".deps/", ".swiftpm/", "SampleApps/")
candidates = set()
for f in glob.glob("**/*.swift", recursive=True):
    if f.startswith(skip):
        continue
    with open(f, encoding="utf-8") as handle:
        if "import XCTest" in handle.read():
            candidates.add(os.path.normpath(f))
for f in sorted(candidates - members):
    print("error: test source not wired into the test project:", f); bad = 1
for f in sorted(m for m in members if m.endswith(".swift") and not os.path.exists(m)):
    print("error: test project references missing file:", f); bad = 1
print("checked %d test sources, %d synchronized members" % (len(candidates), len(members)))
sys.exit(bad)
' || FAILED=1

echo "== 4. Framework project (release XCFrameworks) matches Package.swift"
# AEPUserProfile.xcodeproj is only used to build the release XCFramework. Its target lists its files
# explicitly, so this check keeps it in sync with the Sources folder SwiftPM compiles.
plutil -convert json -o - AEPUserProfile.xcodeproj/project.pbxproj | python3 -c '
import json, os, sys, glob
objs = json.load(sys.stdin)["objects"]
parent = {}
for k, v in objs.items():
    for c in v.get("children", []):
        parent[c] = k
def full_path(k):
    parts = []
    while k in objs:
        v = objs[k]
        if v.get("path"):
            parts.append(v["path"])
        if v.get("sourceTree") not in (None, "<group>"):
            break
        k = parent.get(k)
    return os.path.normpath(os.path.join(*reversed(parts))) if parts else ""
bad = 0
for t in (v for v in objs.values() if v.get("isa") == "PBXNativeTarget"):
    name = t["name"]
    compiled = set()
    for ph in t["buildPhases"]:
        if objs[ph]["isa"] in ("PBXSourcesBuildPhase", "PBXResourcesBuildPhase"):
            for bf in objs[ph].get("files", []):
                ref = objs[bf].get("fileRef")
                if ref:
                    compiled.add(full_path(ref))
    expected = set(glob.glob("AEPUserProfile/Sources/**/*.swift", recursive=True) + glob.glob("AEPUserProfile/Sources/**/*.xcprivacy", recursive=True))
    for f in sorted(expected - compiled):
        print("error: %s target is missing %s" % (name, f)); bad = 1
    for f in sorted(compiled - expected):
        print("error: %s target builds %s, which SwiftPM does not" % (name, f)); bad = 1
    for c in objs[t["buildConfigurationList"]]["buildConfigurations"]:
        bs = objs[c]["buildSettings"]
        for key, want in (("IPHONEOS_DEPLOYMENT_TARGET", "15.0"),):
            if bs.get(key, want) != want:
                print("error: %s %s %s is %s, Package.swift requires %s" % (name, objs[c]["name"], key, bs[key], want)); bad = 1
    print("%s: %d files in sync" % (name, len(expected)))
sys.exit(bad)
' || FAILED=1

if [ "$FAILED" -ne 0 ]; then
  echo "check-test-setup: FAILED"
  exit 1
fi
echo "check-test-setup: OK"
