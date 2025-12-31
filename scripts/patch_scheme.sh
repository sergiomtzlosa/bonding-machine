#!/bin/zsh
# Re-applies shared-scheme tweaks that XcodeGen does not generate.
#
# XcodeGen overwrites BondingMachine.xcodeproj on every `xcodegen generate`
# run, including xcshareddata/xcschemes/BondingMachine.xcscheme. This script
# patches the regenerated scheme so the Run action ships with:
#
#   <MetalAPIValidationSettings isEnabled="NO">
#
# Why: SceneKit's memoryless attachments (depth/stencil resolve targets) trip
# the Metal API Validation layer's _validateTextureView check and Xcode
# surfaces "Memoryless texture" assertion dialogs while the 3D machine view
# renders. Disabling Metal API Validation for the scheme is the documented
# workaround; the shader and API behavior of the app is unaffected.
#
# Usage: scripts/patch_scheme.sh   (run after every xcodegen generate)

set -euo pipefail

SCHEME="$(cd "$(dirname "$0")/.." && pwd)/BondingMachine.xcodeproj/xcshareddata/xcschemes/BondingMachine.xcscheme"

if [[ ! -f "$SCHEME" ]]; then
  echo "patch_scheme: scheme not found at $SCHEME" >&2
  echo "patch_scheme: run /opt/homebrew/bin/xcodegen generate first" >&2
  exit 1
fi

if grep -q 'MetalAPIValidationSettings' "$SCHEME"; then
  echo "patch_scheme: MetalAPIValidationSettings already present"
  exit 0
fi

perl -0pi -e 's{^(\s*)</LaunchAction>}{   <MetalAPIValidationSettings\n      isEnabled = "NO"\n   >\n   </MetalAPIValidationSettings>\n$1</LaunchAction>}m' "$SCHEME"

if grep -q 'MetalAPIValidationSettings' "$SCHEME"; then
  echo "patch_scheme: inserted MetalAPIValidationSettings (isEnabled=NO) into LaunchAction"
else
  echo "patch_scheme: FAILED to insert MetalAPIValidationSettings" >&2
  exit 1
fi
