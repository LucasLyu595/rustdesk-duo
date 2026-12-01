#!/usr/bin/env bash
# Renew the RustDesk Duo app on the iPhone in one command: when a free Apple account's 7-day
# signing runs out (or is about to), this makes a fresh provisioning profile, rebuilds the app
# and reinstalls it. RustDesk's settings and peers on the phone stay.
#
#   bash duo/renew-ios.sh            # renew: fresh 7-day profile, rebuild, reinstall
#   bash duo/renew-ios.sh --pull     # first fast-forward this branch from origin
#   bash duo/renew-ios.sh --full     # also rebuild the Rust library (bash duo/build-ios.sh)
#   bash duo/renew-ios.sh --check    # only report the current profile's expiry and the phone
#   DUO_DEVICE=<udid> bash duo/renew-ios.sh   # pick the iPhone when more than one is connected
#   DUO_DEBUG=1 bash duo/renew-ios.sh         # with the fold-detection overlay
#
# Run it in Terminal on the Mac itself, with the iPhone unlocked and connected by USB or on the
# same network. It uses the one-time setup in docs/DUO.md (Xcode signed in to your Apple ID,
# duo/setup-ios-signing.sh, Developer Mode on the phone) and calls duo/install-ios.sh to build,
# sign and install.
#
# Why the profile step: a reinstall alone does not renew a free account's 7 days, because Xcode
# reuses a profile that is still valid. This script moves the app's old profiles aside (into
# $DUO_LOGS/old-profiles, never deleted) so Xcode makes a new one.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
logs="${DUO_LOGS:-$HOME/rustdesk-duo-logs}"
pbx="$root/flutter/ios/Runner.xcodeproj/project.pbxproj"
lib="$root/target/aarch64-apple-ios/release/liblibrustdesk.a"
# Xcode 16 and later keep profiles in the first; older Xcode used the second.
profile_dirs=(
  "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
  "$HOME/Library/MobileDevice/Provisioning Profiles"
)
upstream_team="HZF9JMC8YN"
upstream_bundle="com.carriez.flutterHbb"

pull=0 full=0 check_only=0
for arg in "$@"; do
  case "$arg" in
    --pull) pull=1 ;;
    --full) full=1 ;;
    --check) check_only=1 ;;
    -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown option: $arg (try --help)" >&2; exit 2 ;;
  esac
done

say() { printf '\n== %s\n' "$*"; }
die() { printf '\nerror: %s\n' "$*" >&2; exit 1; }

# Prints "<expiry, local time>\t<days left>\t<path>" for each profile file given whose
# application-identifier is <TEAM>.<bundle>; reads each with `security cms -D`.
profiles_for_bundle() {
  local bundle="$1"; shift
  [ "$#" -gt 0 ] || return 0
  python3 - "$bundle" "$@" <<'EOF'
import datetime, plistlib, subprocess, sys
bundle, paths = sys.argv[1], sys.argv[2:]
now = datetime.datetime.now(datetime.timezone.utc)
for path in paths:
    try:
        raw = subprocess.run(["security", "cms", "-D", "-i", path],
                             capture_output=True, check=True).stdout
        p = plistlib.loads(raw)
    except Exception:
        continue
    app_id = p.get("Entitlements", {}).get("application-identifier", "")
    if app_id.split(".", 1)[-1] != bundle:
        continue
    exp = p.get("ExpirationDate")
    if exp is None:
        continue
    if exp.tzinfo is None:
        exp = exp.replace(tzinfo=datetime.timezone.utc)
    days = (exp - now).total_seconds() / 86400
    local = exp.astimezone().strftime("%Y-%m-%d %H:%M %Z")
    print(f"{local}\t{days:.1f}\t{path}")
EOF
}

all_profile_files() {
  local d f
  for d in "${profile_dirs[@]}"; do
    [ -d "$d" ] || continue
    for f in "$d"/*.mobileprovision "$d"/*.provisionprofile; do
      [ -f "$f" ] && printf '%s\n' "$f"
    done
  done
  return 0
}

say "Checking the Mac"
[ "$(uname)" = "Darwin" ] || die "run this on the Mac: iOS apps need Xcode."
if [ -n "${SSH_CONNECTION:-}${SSH_TTY:-}" ] && [ "${DUO_ALLOW_SSH:-0}" != "1" ]; then
  die "this looks like an SSH session. Xcode can't reach your Apple account over SSH, so signing
would fail. Run it in Terminal on the Mac itself (or set DUO_ALLOW_SSH=1 to try anyway)."
fi
command -v xcrun >/dev/null || die "Xcode command line tools not found."
command -v flutter >/dev/null || die "flutter not on PATH (install Flutter 3.44.x)."

team="$(awk -F'= |;' '/DEVELOPMENT_TEAM = /{print $2; exit}' "$pbx")"
bundle="$(awk -F'= |;' '/PRODUCT_BUNDLE_IDENTIFIER = /{print $2; exit}' "$pbx")"
if [ -z "$team" ] || [ "$team" = "$upstream_team" ] || [ "$bundle" = "$upstream_bundle" ]; then
  die "the app still has upstream's signing (team $team, bundle $bundle). Run once:
  bash duo/setup-ios-signing.sh <TEAM_ID> <BUNDLE_ID>
with your team ID from Xcode > Settings > Accounts (see docs/DUO.md)."
fi
echo "Signing: team $team, bundle $bundle"

say "Current profile"
files=()   # macOS ships bash 3.2, which has no mapfile
while IFS= read -r f; do files+=("$f"); done < <(all_profile_files)
current="$(profiles_for_bundle "$bundle" "${files[@]+"${files[@]}"}" | sort)"
if [ -n "$current" ]; then
  while IFS=$'\t' read -r when days path; do
    echo "expires $when ($days days left): $(basename "$path")"
  done <<< "$current"
else
  echo "none found for $bundle (Xcode will make one)"
fi

say "Finding the iPhone"
list="$(mktemp)"
trap 'rm -f "$list"' EXIT
xcrun devicectl list devices --json-output "$list" >/dev/null 2>&1 ||
  die "xcrun devicectl could not list devices. Open Xcode once so it finishes installing its components."
device="$(DUO_DEVICE="${DUO_DEVICE:-}" python3 - "$list" <<'EOF'
import json, os, sys
devices = json.load(open(sys.argv[1]))["result"]["devices"]
want = os.environ.get("DUO_DEVICE", "")
phones = [d for d in devices if d.get("hardwareProperties", {}).get("platform") == "iOS"]
def udid(d): return d["hardwareProperties"].get("udid", "")
def name(d): return d.get("deviceProperties", {}).get("name", "iPhone")
def conn(d): return d.get("connectionProperties", {})
if want:
    pick = [d for d in phones if udid(d) == want]
    if not pick:
        print(f"no iPhone with DUO_DEVICE={want} is known to this Mac.", file=sys.stderr); sys.exit(1)
else:
    live = [d for d in phones if conn(d).get("tunnelState") == "connected"
            and conn(d).get("transportType") in ("wired", "localNetwork")]
    wired = [d for d in live if conn(d).get("transportType") == "wired"]
    pick = wired if len(wired) == 1 else live
    if len(pick) != 1:
        if not pick:
            print("no iPhone is connected. Plug the Duo in by USB (or wake it on the same network) "
                  "and unlock it.", file=sys.stderr)
        else:
            print("more than one iPhone is connected; pick one:", file=sys.stderr)
            for d in pick:
                print(f"  DUO_DEVICE={udid(d)} bash duo/renew-ios.sh   # {name(d)}", file=sys.stderr)
        sys.exit(1)
d = pick[0]
c = conn(d)
if c.get("pairingState", "paired") != "paired":
    print(f"{name(d)} isn't paired with this Mac. Connect it by USB, unlock it and tap Trust.",
          file=sys.stderr); sys.exit(1)
dev_mode = d.get("deviceProperties", {}).get("developerModeStatus", "enabled")
if dev_mode != "enabled":
    print(f"Developer Mode is off on {name(d)}. Turn it on in Settings > Privacy & Security > "
          "Developer Mode (the phone restarts), then run this again.", file=sys.stderr); sys.exit(1)
print(f"{udid(d)}\t{name(d)}\t{c.get('transportType', '?')}")
EOF
)" || die "the iPhone isn't ready (see above)."
IFS=$'\t' read -r device device_name transport <<< "$device"
echo "$device_name ($transport), $device"

if [ "$check_only" -eq 1 ]; then
  echo
  echo "Checked only; nothing changed. Run without --check to renew."
  exit 0
fi

if [ "$pull" -eq 1 ]; then
  say "Updating the code"
  branch="$(git -C "$root" rev-parse --abbrev-ref HEAD)"
  git -C "$root" pull --ff-only origin "$branch" ||
    die "couldn't fast-forward $branch. Sort out the checkout (git status), or run without --pull."
fi

if [ "$full" -eq 0 ]; then
  if [ ! -f "$lib" ]; then
    echo "No Rust library yet, so this run builds it first (slow the first time)."
    full=1
  elif [ -n "$(cd "$root" && find src libs Cargo.toml Cargo.lock build.rs -newer "$lib" \
                 \( -name '*.rs' -o -name 'Cargo.*' -o -name 'build.rs' \) -print -quit 2>/dev/null)" ]; then
    echo "Rust sources changed since the Rust library was built, so this run rebuilds it."
    full=1
  fi
fi
if [ "$full" -eq 1 ]; then
  say "Rebuilding the Rust library and bridge"
  bash "$root/duo/build-ios.sh"
fi

say "Making room for a fresh 7-day profile"
if [ -n "$current" ]; then
  stash="$logs/old-profiles/$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$stash"
  while IFS=$'\t' read -r _ _ path; do
    mv "$path" "$stash/"
    echo "moved aside: $(basename "$path")"
  done <<< "$current"
  echo "(kept in $stash; move them back if you need to)"
else
  echo "nothing to move"
fi

say "Building, signing and installing"
mkdir -p "$logs"
log="$logs/renew-$(date +%Y%m%d-%H%M%S).log"
if ! DUO_DEVICE="$device" DUO_LOGS="$logs" bash "$root/duo/install-ios.sh" 2>&1 | tee "$log"; then
  echo
  if grep -qiE 'No Accounts|No account for team|Sign in with your Apple ID|session has expired' "$log"; then
    die "Xcode isn't signed in to the Apple ID for team $team. Open Xcode > Settings > Accounts,
sign in (or re-enter the password), then run this again."
  elif grep -qiE 'maximum number of apps|App ID limit|registered app IDs' "$log"; then
    die "the free account hit Apple's limit of new app IDs for this week. Reuse the same bundle ID
($bundle) rather than a new one, or wait a few days."
  elif grep -qiE 'No profiles for|requires a provisioning profile|Provisioning profile .* doesn.t' "$log"; then
    die "Xcode couldn't make a profile for $bundle. Open flutter/ios/Runner.xcworkspace in Xcode,
select Runner > Signing & Capabilities, let it fix signing once, then run this again."
  elif grep -qiE 'device (is|was) locked|could not be, unlocked|passcode' "$log"; then
    die "the iPhone is locked. Unlock it and run this again."
  fi
  die "the build or install failed; the full log is $log."
fi

say "Done"
embedded="$logs/dd/Build/Products/Release-iphoneos/Runner.app/embedded.mobileprovision"
new="$(profiles_for_bundle "$bundle" "$embedded")"
if [ -n "$new" ]; then
  IFS=$'\t' read -r when days _ <<< "$new"
  echo "Installed on $device_name. This install works until $when ($days days)."
  printf '%s\trenewed %s\texpires %s\n' "$device_name" "$(date '+%Y-%m-%d %H:%M %Z')" "$when" \
    >> "$logs/renewals.txt"
  echo "Logged in $logs/renewals.txt. Run bash duo/renew-ios.sh again before then."
  echo "If the app won't open, trust your Apple ID on the phone once: Settings > General >"
  echo "VPN & Device Management."
else
  echo "Installed on $device_name, but couldn't read the new profile's expiry from $embedded."
fi
