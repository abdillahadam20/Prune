"""Writes packaging/dmg-DS_Store, the look of the opened disk: window, background and icon places.

Only needed after changing the layout or the background; release.sh copies the result.
  python3 -m venv /tmp/v && /tmp/v/bin/pip install ds_store mac_alias
  /tmp/v/bin/python packaging/dmg-layout.py
"""
import os, subprocess, tempfile
from ds_store import DSStore
from mac_alias import Alias

here = os.path.dirname(os.path.abspath(__file__))
picture = os.path.join(here, "dmg-background.tiff")
out = os.path.join(here, "dmg-DS_Store")

with tempfile.TemporaryDirectory() as tmp:
    tmp = os.path.realpath(tmp)
    disk, image = os.path.join(tmp, "disk"), os.path.join(tmp, "a.dmg")
    os.makedirs(os.path.join(tmp, "src", ".background"))
    os.mkdir(disk)
    subprocess.check_call(["cp", picture, os.path.join(tmp, "src", ".background", "background.tiff")])
    subprocess.check_call(["hdiutil", "create", "-quiet", "-volname", "Prune", "-fs", "HFS+", "-format", "UDRW",
                           "-srcfolder", os.path.join(tmp, "src"), image])
    subprocess.check_call(["hdiutil", "attach", "-quiet", "-nobrowse", "-mountpoint", disk, image])
    try:
        alias = Alias.for_file(os.path.join(disk, ".background", "background.tiff"))
    finally:
        subprocess.check_call(["hdiutil", "detach", "-quiet", disk])

# Where the disk appears on everyone's Mac, not where it was mounted here.
alias.volume.posix_path = b"/Volumes/Prune"

if os.path.exists(out):
    os.remove(out)
with DSStore.open(out, "w+") as d:
    d["."]["vSrn"] = ("long", 1)
    # 660 x 400 for the content, and 32 for the title bar.
    d["."]["bwsp"] = {
        "WindowBounds": "{{240, 240}, {660, 432}}", "ShowSidebar": False, "ShowStatusBar": False,
        "ShowTabView": False, "ShowToolbar": False, "ShowPathbar": False, "ContainerShowSidebar": False,
        "PreviewPaneVisibility": False, "SidebarWidth": 0,
    }
    d["."]["icvp"] = {
        "viewOptionsVersion": 1, "backgroundType": 2, "backgroundImageAlias": alias.to_bytes(),
        "backgroundColorRed": 1.0, "backgroundColorGreen": 1.0, "backgroundColorBlue": 1.0,
        "gridOffsetX": 0.0, "gridOffsetY": 0.0, "gridSpacing": 100.0, "arrangeBy": "none",
        "showIconPreview": True, "showItemInfo": False, "labelOnBottom": True,
        "textSize": 14.0, "iconSize": 112.0, "scrollPositionX": 0.0, "scrollPositionY": 0.0,
    }
    d["."]["icvl"] = ("type", b"icnv")
    d["Prune.app"]["Iloc"] = (165, 186)
    d["Applications"]["Iloc"] = (495, 186)
print(out)
