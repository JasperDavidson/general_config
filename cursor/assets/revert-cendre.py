#!/usr/bin/env python3

import os
import re
import shutil
from pathlib import Path

home = Path.home()
settings_path = Path(os.environ.get(
    "CENDRE_SETTINGS_PATH",
    home / "Library/Application Support/Cursor/User/settings.json",
))
backup_path = Path(os.environ.get(
    "CENDRE_BACKUP_PATH",
    settings_path.with_name("settings.before-cendre-rollback.json"),
))
extension_path = Path(os.environ.get(
    "CENDRE_EXTENSION_PATH",
    home / ".cursor/extensions/local.cendre-theme-1.0.0",
))

raw_settings = settings_path.read_bytes()
backup_path.write_bytes(raw_settings)
settings = raw_settings.decode("utf-8")

patterns = (
    r'(?m)^[ \t]*"workbench\.colorTheme"[ \t]*:[ \t]*"Cendre"[ \t]*,?[ \t]*(?:\r?\n|$)',
    r'(?m)^[ \t]*"workbench\.preferredDarkColorTheme"[ \t]*:[ \t]*"Cendre"[ \t]*,?[ \t]*(?:\r?\n|$)',
)
removed = 0
for pattern in patterns:
    settings, count = re.subn(pattern, "", settings)
    removed += count

replacement = settings_path.with_suffix(".json.tmp")
replacement.write_text(settings, encoding="utf-8")
replacement.replace(settings_path)
shutil.rmtree(extension_path, ignore_errors=True)

print(f"Removed {removed} Cendre settings; saved the prior settings to {backup_path}")
