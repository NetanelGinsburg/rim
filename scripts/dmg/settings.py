# The window people see when they open Rim.dmg. Read by dmgbuild, from scripts/build.sh.
files = ["build/Rim.app"]
symlinks = {"Applications": "/Applications"}
icon = "assets/Rim.icns"
background = "scripts/dmg/background.tiff"
format = "UDZO"
window_rect = ((300, 220), (640, 516))
default_view = "icon-view"
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
icon_size = 112
text_size = 14
icon_locations = {"Rim.app": (150, 158), "Applications": (490, 158)}
