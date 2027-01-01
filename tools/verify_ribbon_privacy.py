"""Check first-party privacy resources in the actual build, not SDK sub-bundles."""
import argparse
import json
from pathlib import Path
import plistlib
import re


def verify(bundle: Path) -> None:
    app = (bundle / "Products/Applications/BibleApp.app"
           if bundle.suffix == ".xcarchive" else bundle)
    widget = app / "PlugIns/BibleAppWidgets.appex"
    errors = []
    for target, expected in [
        (app, {"UserDefaults": {"CA92.1", "1C8F.1"}, "SystemBootTime": {"35F9.1"}}),
        (widget, {"UserDefaults": {"1C8F.1"}}),
    ]:
        path = target / "PrivacyInfo.xcprivacy"
        if not path.is_file():
            errors.append(f"missing {path}")
            continue
        data = plistlib.loads(path.read_bytes())
        if data.get("NSPrivacyTracking") is not False or data.get("NSPrivacyTrackingDomains"):
            errors.append(f"review tracking declarations in {path}")
        reasons = {row["NSPrivacyAccessedAPIType"]: set(row["NSPrivacyAccessedAPITypeReasons"])
                   for row in data["NSPrivacyAccessedAPITypes"]}
        for api, codes in expected.items():
            missing = codes - reasons.get("NSPrivacyAccessedAPICategory" + api, set())
            if missing:
                errors.append(f"{target.name} {api} missing {sorted(missing)}")

        if target == app:
            collected = {row["NSPrivacyCollectedDataType"]: row
                         for row in data.get("NSPrivacyCollectedDataTypes", [])}
            for name in ("CrashData", "DeviceID"):
                row = collected.get("NSPrivacyCollectedDataType" + name, {})
                if (row.get("NSPrivacyCollectedDataTypeTracking") is not False or
                        "NSPrivacyCollectedDataTypePurposeAppFunctionality" not in
                        row.get("NSPrivacyCollectedDataTypePurposes", [])):
                    errors.append(f"review {name} diagnostic disclosure")

    info = plistlib.loads((app / "Info.plist").read_bytes())
    for key in (
        "FIREBASE_ANALYTICS_COLLECTION_ENABLED",
        "FirebaseAutomaticScreenReportingEnabled",
        "FirebaseCrashlyticsCollectionEnabled",
        "GOOGLE_ANALYTICS_IDFV_COLLECTION_ENABLED",
        "GOOGLE_ANALYTICS_DEFAULT_ALLOW_ANALYTICS_STORAGE",
        "GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_STORAGE",
        "GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_USER_DATA",
        "GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_PERSONALIZATION_SIGNALS",
    ):
        if info.get(key) is not False:
            errors.append(f"{key} must default to false")
    policy = json.loads((app / "RibbonPrivacy.json").read_text(encoding="utf-8"))
    if not re.fullmatch(r"[A-Za-z0-9._+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}", policy["supportEmail"]):
        errors.append("invalid support email")
    if not policy["sections"] or not all(s["title"] and s["body"] for s in policy["sections"]):
        errors.append("empty policy content")
    if errors:
        raise SystemExit("\n".join(errors))
    print(f"PASS {app.name} + {widget.name} · privacy manifests, policy and Firebase defaults")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path, help="Path to the .xcarchive or .app")
    verify(parser.parse_args().bundle)
