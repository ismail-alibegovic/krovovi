#!/usr/bin/env python3
"""Enable user-visible card export from the generated Xcode project (M3)."""
import plistlib
import sys
from pathlib import Path

root = Path(sys.argv[1])
plist = root.parent / root.stem / f"{root.stem}-Info.plist"
with plist.open("rb") as stream:
    body = plistlib.load(stream)
body["UIFileSharingEnabled"] = True
body["LSSupportsOpeningDocumentsInPlace"] = True
with plist.open("wb") as stream:
    plistlib.dump(body, stream)
