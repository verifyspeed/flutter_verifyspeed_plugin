#!/bin/sh
# Copies a released version of the VerifySpeed iOS SDK into the plugin.
# Usage: tool/update_ios_sdk.sh <tag> [path of the VerifySpeed_IOS_SDK repository]
set -eu

if [ $# -lt 1 ]; then
    echo "Usage: tool/update_ios_sdk.sh <tag> [path of the VerifySpeed_IOS_SDK repository]" >&2
    exit 1
fi

root=$(cd "$(dirname "$0")/.." && pwd)
tag="$1"
repository="${2:-$root/../VerifySpeed_IOS_SDK}"
folder="$root/ios/flutter_verifyspeed_plugin"
framework="VerifySpeed_IOS.xcframework"
new=$(mktemp -d)

trap 'rm -rf "$new"' EXIT

# From the tag, and not from the working folder, which can have unreleased changes.
git -C "$repository" archive --output "$new/sdk.tar" "refs/tags/$tag" "$framework"
tar -xf "$new/sdk.tar" -C "$new"

rm -rf "${folder:?}/$framework"
mv "$new/$framework" "$folder/$framework"
echo "$tag" > "$folder/SDK_VERSION"
echo "The plugin now has the iOS SDK $tag"
