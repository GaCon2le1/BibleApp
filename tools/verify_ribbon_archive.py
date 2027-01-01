"""Check a local, device-signed Ribbon archive before opening Xcode Organizer.

No network calls, profile updates or uploads. Apple's distribution validation
is a separate step. Never print profile contents, UDIDs or signing identities.
"""
import argparse
from datetime import datetime, timezone
from pathlib import Path
import plistlib
import re
import subprocess

from verify_ribbon_privacy import verify as verify_privacy


APP_ID = "com.trailbyte.bible.widget"
GROUP = "group." + APP_ID


def require(ok, message):
    if not ok:
        raise ValueError(message)


def command(*args):
    result = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if result.returncode:
        raise ValueError(f"{args[0]} failed for {Path(args[-1]).name}")
    return result.stdout


def plist(path):
    return plistlib.loads(path.read_bytes())


def uuids(path):
    output = command("xcrun", "dwarfdump", "--uuid", path).decode()
    return set(re.findall(r"UUID: ([0-9A-Fa-f-]+) \(([^)]+)\)", output))


def check_target(root, bundle, bundle_id, version, build, distribution):
    info = plist(bundle / "Info.plist")
    for field, value in (
        ("CFBundleIdentifier", bundle_id),
        ("MinimumOSVersion", "18.0"),
        ("DTPlatformName", "iphoneos"),
        ("CFBundleShortVersionString", version),
        ("CFBundleVersion", build),
    ):
        require(info.get(field) == value, f"{bundle.name} expected {field} = {value}")
    command("codesign", "--verify", "--strict", bundle)
    ent = plistlib.loads(command("codesign", "-d", "--entitlements", ":-", bundle))
    profile = plistlib.loads(command("security", "cms", "-D", "-i", bundle / "embedded.mobileprovision"))
    require(profile["ExpirationDate"] > datetime.now(timezone.utc).replace(tzinfo=None),
            f"{bundle.name} expired profile")
    team = ent["com.apple.developer.team-identifier"]
    require(team in profile["TeamIdentifier"], f"{bundle.name} profile team mismatch")
    for permissions in (ent, profile["Entitlements"]):
        require(permissions.get("application-identifier") == f"{team}.{bundle_id}",
                f"{bundle.name} App ID mismatch")
        require(GROUP in permissions.get("com.apple.security.application-groups", []),
                f"{bundle.name} missing shared App Group")
    binary = bundle / info["CFBundleExecutable"]
    ids = uuids(binary)
    symbols = root / "dSYMs" / (bundle.name + ".dSYM") / "Contents/Resources/DWARF" / binary.name
    require(any(arch == "arm64" for _, arch in ids) and ids == uuids(symbols),
            f"{bundle.name} missing arm64 or mismatched dSYM")
    development = bool(ent.get("get-task-allow"))
    require(development == bool(profile["Entitlements"].get("get-task-allow")),
            f"{bundle.name} inconsistent debugging entitlement")
    if distribution:
        require(not development and ent.get("beta-reports-active") is True and
                "ProvisionedDevices" not in profile and not profile.get("ProvisionsAllDevices"),
                f"{bundle.name} expected an App Store distribution signature")
    print(f"PASS {bundle.name} · {version} ({build}) · iOS 18.0 · arm64 · signature, App Group, dSYM")
    return team, development


def check_app(root, app, version, build, distribution):
    widget = app / "PlugIns/BibleAppWidgets.appex"
    verify_privacy(app)
    team, development = check_target(root, app, APP_ID, version, build, distribution)
    require((team, development) == check_target(root, widget, APP_ID + ".BibleAppWidgets",
                                              version, build, distribution),
            "App and widget must use the same signing team and signing mode")
    for framework in (app / "Frameworks").glob("*.framework"):
        command("codesign", "--verify", "--strict", framework)
    info = plist(app / "Info.plist")
    require("audio" in info.get("UIBackgroundModes", []) and info.get("NSSupportsLiveActivities"),
            "Missing audio background mode or Live Activities")
    require(info.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon", {}).get("CFBundleIconName") == "RibbonIcon",
            "Missing RibbonIcon")
    require(plist(app / "GoogleService-Info.plist").get("BUNDLE_ID") == APP_ID, "Firebase bundle ID mismatch")
    require(not info.get("NSAppTransportSecurity", {}).get("NSAllowsArbitraryLoads"),
            "Review unrestricted transport security")
    print("PASS RibbonIcon, audio, Live Activities, Firebase bundle ID and transport settings")
    return team, development


def check_archive(root, version, build, exported):
    require(root.suffix == ".xcarchive", "Expected an .xcarchive")
    app = root / "Products/Applications/BibleApp.app"
    team, development = check_app(root, app, version, build, False)
    if exported:
        require(check_app(root, exported, version, build, True) == (team, False),
                "Export uses a different team")
        print("PASS App Store distribution profile and beta entitlements on exported app and widget")
    elif development:
        print("Development signature. Distribution signing still required for TestFlight.")
    print("Local checks only. App Store Connect validation and upload are separate.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--exported-app", type=Path, help="Path to Payload/BibleApp.app from the exported IPA")
    args = parser.parse_args()
    try:
        check_archive(args.archive, args.version, args.build, args.exported_app)
    except (ValueError, KeyError, OSError, plistlib.InvalidFileException) as error:
        raise SystemExit(f"FAIL {error}")
