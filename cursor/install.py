#!/usr/bin/env python3

import argparse
import filecmp
import json
import os
import re
import shutil
import stat
import subprocess
import sys
from pathlib import Path

EXTENSIONS = (
    ("vscodevim.vim", "1.32.4"),
    ("ms-python.python", "2025.6.1"),
    ("anysphere.cursorpyright", "1.0.12"),
    ("ms-python.debugpy", "2026.6.0"),
    ("charliermarsh.ruff", "2026.68.0"),
    ("llvm-vs-code-extensions.vscode-clangd", "0.6.0"),
)

VIM_MAPPINGS = (
    {"before": ["g", "d"], "after": ["<C-]>"]},
    {"before": ["g", "r"], "commands": ["editor.action.goToReferences"]},
    {"before": ["g", "I"], "commands": ["editor.action.goToImplementation"]},
    {"before": ["g", "y"], "commands": ["editor.action.goToTypeDefinition"]},
    {"before": ["g", "z"], "commands": ["editor.action.rename"]},
)
TARGET_CHORDS = {tuple(mapping["before"]) for mapping in VIM_MAPPINGS}


def log(message: str) -> None:
    print(f"==> {message}")


def default_settings_path() -> Path:
    override = os.environ.get("CURSOR_SETTINGS_PATH")
    if override:
        return Path(override).expanduser()
    if sys.platform == "darwin":
        return Path.home() / "Library/Application Support/Cursor/User/settings.json"
    if sys.platform.startswith("linux"):
        return (
            Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
            / "Cursor/User/settings.json"
        )
    appdata = os.environ.get("APPDATA")
    if appdata:
        return Path(appdata) / "Cursor/User/settings.json"
    raise RuntimeError("Cannot determine the Cursor settings path on this platform")


def strip_jsonc(source: str) -> str:
    output: list[str] = []
    index = 0
    in_string = False
    escaped = False
    while index < len(source):
        char = source[index]
        next_char = source[index + 1] if index + 1 < len(source) else ""
        if in_string:
            output.append(char)
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            index += 1
            continue
        if char == '"':
            in_string = True
            output.append(char)
            index += 1
            continue
        if char == "/" and next_char == "/":
            output.extend((" ", " "))
            index += 2
            while index < len(source) and source[index] not in "\r\n":
                output.append(" ")
                index += 1
            continue
        if char == "/" and next_char == "*":
            output.extend((" ", " "))
            index += 2
            while index < len(source):
                if (
                    source[index] == "*"
                    and index + 1 < len(source)
                    and source[index + 1] == "/"
                ):
                    output.extend((" ", " "))
                    index += 2
                    break
                output.append(source[index] if source[index] in "\r\n" else " ")
                index += 1
            continue
        output.append(char)
        index += 1
    return re.sub(r",(\s*[}\]])", r"\1", "".join(output))


def load_settings(path: Path) -> tuple[dict, bytes]:
    if not path.exists():
        return {}, b""
    raw = path.read_bytes()
    parsed = json.loads(strip_jsonc(raw.decode("utf-8-sig")))
    if not isinstance(parsed, dict):
        raise ValueError(f"Cursor settings must be a JSON object: {path}")
    return parsed, raw


def backup_destination(path: Path, backup_root: Path) -> Path:
    try:
        relative = path.resolve().relative_to(Path.home().resolve())
    except ValueError:
        relative = Path("external") / path.as_posix().lstrip("/")
    destination = backup_root / relative
    suffix = 1
    while destination.exists():
        destination = destination.with_name(f"{destination.name}.{suffix}")
        suffix += 1
    return destination


def backup_path(path: Path, backup_root: Path, dry_run: bool) -> None:
    if not path.exists() and not path.is_symlink():
        return
    destination = backup_destination(path, backup_root)
    log(f"Backing up {path} -> {destination}")
    if dry_run:
        return
    destination.parent.mkdir(parents=True, exist_ok=True)
    if path.is_dir() and not path.is_symlink():
        shutil.copytree(path, destination, symlinks=True)
    else:
        shutil.copy2(path, destination, follow_symlinks=False)


def trees_equal(left: Path, right: Path) -> bool:
    comparison = filecmp.dircmp(left, right)
    if comparison.left_only or comparison.right_only or comparison.funny_files:
        return False
    if any(
        not filecmp.cmp(left / name, right / name, shallow=False)
        for name in comparison.common_files
    ):
        return False
    return all(
        trees_equal(left / name, right / name) for name in comparison.common_dirs
    )


def replace_tree(source: Path, target: Path, dry_run: bool) -> None:
    if target.is_dir() and not target.is_symlink() and trees_equal(source, target):
        return
    log(f"Installing {target}")
    if dry_run:
        return
    if target.is_symlink() or target.is_file():
        target.unlink()
    elif target.exists():
        shutil.rmtree(target)
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(source, target)


def sync_tree(source: Path, target: Path, backup_root: Path, dry_run: bool) -> None:
    if target.is_dir() and not target.is_symlink() and trees_equal(source, target):
        return
    backup_path(target, backup_root, dry_run)
    replace_tree(source, target, dry_run)


def sync_file(
    source: Path,
    target: Path,
    backup_root: Path,
    dry_run: bool,
    executable: bool = False,
) -> None:
    source_bytes = source.read_bytes()
    if target.is_file() and target.read_bytes() == source_bytes:
        if executable and not os.access(target, os.X_OK):
            log(f"Making executable: {target}")
            if not dry_run:
                target.chmod(
                    target.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH
                )
        return
    backup_path(target, backup_root, dry_run)
    log(f"Installing {target}")
    if dry_run:
        return
    if target.exists() or target.is_symlink():
        if target.is_dir() and not target.is_symlink():
            shutil.rmtree(target)
        else:
            target.unlink()
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(source_bytes)
    if executable:
        target.chmod(target.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def merge_settings(settings: dict) -> dict:
    merged = dict(settings)
    merged.update(
        {
            "window.autoDetectColorScheme": True,
            "workbench.colorTheme": "Cendre",
            "workbench.preferredDarkColorTheme": "Cendre",
            "editor.formatOnSave": True,
            "terminal.integrated.fontFamily": "JetBrainsMono NFM",
        }
    )

    python_settings = merged.get("[python]", {})
    python_settings = dict(python_settings) if isinstance(python_settings, dict) else {}
    python_settings["editor.defaultFormatter"] = "charliermarsh.ruff"
    merged["[python]"] = python_settings

    cpp_settings = merged.get("[cpp]", {})
    cpp_settings = dict(cpp_settings) if isinstance(cpp_settings, dict) else {}
    cpp_settings["editor.defaultFormatter"] = "llvm-vs-code-extensions.vscode-clangd"
    merged["[cpp]"] = cpp_settings

    mappings = merged.get("vim.normalModeKeyBindingsNonRecursive", [])
    if not isinstance(mappings, list):
        raise ValueError("vim.normalModeKeyBindingsNonRecursive must be an array")
    preserved = [
        mapping
        for mapping in mappings
        if not isinstance(mapping, dict)
        or tuple(mapping.get("before", ())) not in TARGET_CHORDS
    ]
    merged["vim.normalModeKeyBindingsNonRecursive"] = preserved + [
        dict(mapping) for mapping in VIM_MAPPINGS
    ]
    return merged


def configure_settings(path: Path, backup_root: Path, dry_run: bool) -> None:
    current, raw = load_settings(path)
    merged = merge_settings(current)
    if merged == current:
        log(f"Cursor settings already configured: {path}")
        return
    if raw:
        backup_path(path, backup_root, dry_run)
    log(f"Merging Cursor settings: {path}")
    if dry_run:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    replacement = path.with_suffix(".json.tmp")
    replacement.write_text(
        json.dumps(merged, indent=4, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    replacement.replace(path)


def installed_extensions(cursor_cli: Path) -> dict[str, str]:
    result = subprocess.run(
        [str(cursor_cli), "--list-extensions", "--show-versions"],
        check=True,
        text=True,
        capture_output=True,
    )
    versions: dict[str, str] = {}
    for line in result.stdout.splitlines():
        if "@" in line:
            extension_id, version = line.rsplit("@", 1)
            versions[extension_id] = version
    return versions


def install_extension(
    cursor_cli: Path, extension_id: str, version: str, dry_run: bool
) -> None:
    specification = f"{extension_id}@{version}"
    if dry_run:
        log(f"Would install Cursor extension {specification}")
        return
    log(f"Installing Cursor extension {specification}")
    try:
        subprocess.run(
            [str(cursor_cli), "--install-extension", specification, "--force"],
            check=True,
        )
    except subprocess.CalledProcessError:
        log(f"Exact version unavailable; installing current compatible {extension_id}")
        subprocess.run(
            [str(cursor_cli), "--install-extension", extension_id, "--force"],
            check=True,
        )


def configure_extensions(cursor_cli: Path, assets: Path, dry_run: bool) -> bool:
    versions = installed_extensions(cursor_cli)
    for extension_id, version in EXTENSIONS:
        if versions.get(extension_id) != version:
            install_extension(cursor_cli, extension_id, version, dry_run)

    cendre_changed = versions.get("local.cendre-theme") != "1.0.0"
    if cendre_changed:
        vsix = assets / "cendre-theme-1.0.0.vsix"
        log("Installing Cursor extension local.cendre-theme@1.0.0")
        if not dry_run:
            subprocess.run(
                [str(cursor_cli), "--install-extension", str(vsix), "--force"],
                check=True,
            )
    return cendre_changed


def validate_assets(assets: Path) -> None:
    for path in (
        assets / "skills/prewalk/config.json",
        assets / "extensions/local.cendre-theme-1.0.0/package.json",
        assets / "extensions/local.cendre-theme-1.0.0/themes/cendre-color-theme.json",
    ):
        json.loads(path.read_text(encoding="utf-8"))
    if not (assets / "cendre-theme-1.0.0.vsix").is_file():
        raise FileNotFoundError("Missing packaged Cendre extension")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Install the repository's Cursor customization"
    )
    parser.add_argument("--cursor-cli", type=Path, required=True)
    parser.add_argument(
        "--assets", type=Path, default=Path(__file__).with_name("assets")
    )
    parser.add_argument("--cursor-root", type=Path, default=Path.home() / ".cursor")
    parser.add_argument("--settings-path", type=Path, default=default_settings_path())
    parser.add_argument("--backup-dir", type=Path, required=True)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument(
        "--skip-extensions", action="store_true", help=argparse.SUPPRESS
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    assets = args.assets.resolve()
    validate_assets(assets)

    prewalk_source = assets / "skills/prewalk"
    cendre_source = assets / "extensions/local.cendre-theme-1.0.0"
    prewalk_target = args.cursor_root / "skills/prewalk"
    cendre_target = args.cursor_root / "extensions/local.cendre-theme-1.0.0"

    sync_tree(prewalk_source, prewalk_target, args.backup_dir, args.dry_run)
    if (cendre_target.exists() or cendre_target.is_symlink()) and not (
        cendre_target.is_dir()
        and not cendre_target.is_symlink()
        and trees_equal(cendre_source, cendre_target)
    ):
        backup_path(cendre_target, args.backup_dir, args.dry_run)

    if not args.skip_extensions:
        configure_extensions(args.cursor_cli, assets, args.dry_run)

    replace_tree(cendre_source, cendre_target, args.dry_run)
    sync_file(
        assets / "revert-cendre.py",
        args.cursor_root / "revert-cendre.py",
        args.backup_dir,
        args.dry_run,
        executable=True,
    )
    configure_settings(args.settings_path, args.backup_dir, args.dry_run)
    log("Cursor customization complete")


if __name__ == "__main__":
    main()
