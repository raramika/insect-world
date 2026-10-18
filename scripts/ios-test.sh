#!/usr/bin/env bash
# 跑原生测试。模拟器不写死型号：Xcode 每年换一批机型，写死的名字一升级就找不到，
# 与 CI 一样取第一台可用的 iPhone；要指定型号时设 IOS_SIMULATOR="iPhone 18 Pro"。
#
# 用法：scripts/ios-test.sh <-only-testing 目标>
set -euo pipefail

target="${1:?需要 -only-testing 目标，例如 InsectWorldTests}"

if [[ -n "${IOS_SIMULATOR:-}" ]]; then
  destination="platform=iOS Simulator,name=${IOS_SIMULATOR}"
else
  device_id="$(xcrun simctl list devices available | awk -F '[()]' '/iPhone/ { print $2; exit }')"
  if [[ -z "$device_id" ]]; then
    echo "没有可用的 iPhone 模拟器：在 Xcode › Settings › Components 里装一个 iOS 运行时" >&2
    exit 1
  fi
  destination="platform=iOS Simulator,id=${device_id}"
fi

cd "$(dirname "$0")/../ios"
xcodegen generate
xcodebuild -project InsectWorld.xcodeproj -scheme InsectWorld \
  -destination "$destination" \
  -only-testing:"$target" test CODE_SIGNING_ALLOWED=NO
