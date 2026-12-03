#!/usr/bin/env python3
import argparse
import plistlib
import shutil
import zipfile
from pathlib import Path

EXTENSIONS = {
    "MinisFileProvider.appex": "FileProvider",
    "MinisShare.appex": "ShareExtension",
    "AgentWidgetExtension.appex": "AgentWidget",
}


def read_plist(path):
    with path.open("rb") as f:
        return plistlib.load(f)


def write_plist(path, value):
    with path.open("wb") as f:
        plistlib.dump(value, f, fmt=plistlib.FMT_XML, sort_keys=False)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--source", required=True)
    parser.add_argument("--app-group", required=True)
    parser.add_argument("--base-bundle-id", required=True)
    parser.add_argument("--work", default="work")
    args = parser.parse_args()

    if not args.app_group.startswith("group."):
        raise SystemExit("APP_GROUP must be a group identifier.")
    if not args.base_bundle_id or " " in args.base_bundle_id:
        raise SystemExit("BASE_BUNDLE_ID is invalid.")

    work = Path(args.work)
    unpacked = work / "unpacked"
    if unpacked.exists():
        shutil.rmtree(unpacked)
    unpacked.mkdir(parents=True)

    with zipfile.ZipFile(args.input) as archive:
        archive.extractall(unpacked)

    app = unpacked / "Payload" / "Minis.app"
    if not app.is_dir():
        raise SystemExit("IPA does not contain Payload/Minis.app")

    for name in EXTENSIONS:
        if not (app / "PlugIns" / name).is_dir():
            raise SystemExit(f"Expected extension missing: {name}")

    info = read_plist(app / "Info.plist")
    info["CFBundleIdentifier"] = args.base_bundle_id
    for url_type in info.get("CFBundleURLTypes", []):
        url_type["CFBundleURLSchemes"] = [
            "minisss" if scheme == "minis" else scheme
            for scheme in url_type.get("CFBundleURLSchemes", [])
        ]
    write_plist(app / "Info.plist", info)

    for name, suffix in EXTENSIONS.items():
        path = app / "PlugIns" / name / "Info.plist"
        info = read_plist(path)
        info["CFBundleIdentifier"] = f"{args.base_bundle_id}.{suffix}"
        if name == "MinisFileProvider.appex":
            info["NSExtension"]["NSExtensionFileProviderDocumentGroup"] = args.app_group
        write_plist(path, info)

    source = Path(args.source).read_text(encoding="utf-8")
    placeholder = 'static NSString *const kNewGroup = @"group.CHANGE.ME";'
    if placeholder not in source:
        raise SystemExit("Could not find kNewGroup placeholder in MinisGroupFix2.m")
    configured = work / "MinisGroupFix2.configured.m"
    configured.write_text(
        source.replace(placeholder, f'static NSString *const kNewGroup = @"{args.app_group}";'),
        encoding="utf-8",
    )

    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for path in sorted(unpacked.rglob("*")):
            if path.is_file():
                archive.write(path, path.relative_to(unpacked).as_posix())

    print(f"Prepared IPA: {output} ({output.stat().st_size} bytes)")
    print(f"App Group: {args.app_group}")
    print(f"Bundle ID: {args.base_bundle_id}")


if __name__ == "__main__":
    main()
