#!/usr/bin/env python3
"""The parts of Dolphin that no config file holds: its sidebar, which KDE rewrites all the time, and the detailed view as
the default. Both only if there are none yet, so this never touches a sidebar or a view that somebody made."""
import os, pathlib, time
from xml.sax.saxutils import escape

home = pathlib.Path.home()
data = home / '.local/share'

# name, place, icon, and whether KDE has it by itself. Folders that don't exist are left out
places = [('home', home, 'user-home', True),
          ('dox', home / 'dox', 'folder-documents', True),
          ('dlds', home / 'dlds', 'folder-downloads', True),
          ('mus', home / 'mus', 'folder-music', True),
          ('vids', home / 'vids', 'folder-videos', True),
          ('pix', home / 'pix', 'folder-pictures', True),
          ('games', data / 'games', 'my-games', False),
          ('trash', 'trash:/', 'user-trash', True)]
sidebar = data / 'user-places.xbel'
if sidebar.exists():
    print('Dolphin: there is a sidebar already, left as it is')
else:
    now, items = int(time.time()), ''
    for number, (name, place, icon, system) in enumerate(places):
        if isinstance(place, pathlib.Path):
            if not place.is_dir(): continue
            place = place.as_uri()
        items += f''' <bookmark href="{escape(place, {'"': '&quot;'})}">
  <title>{name}</title>
  <info>
   <metadata owner="http://freedesktop.org"><bookmark:icon name="{icon}"/></metadata>
   <metadata owner="http://www.kde.org"><ID>{now}/{number}</ID>{'<isSystemItem>true</isSystemItem>' if system else ''}</metadata>
  </info>
 </bookmark>
'''
    # version 4 and withBaloo: KDE adds its own places to a list that looks older
    sidebar.parent.mkdir(parents=True, exist_ok=True)
    sidebar.write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE xbel>
<xbel xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks" xmlns:kdepriv="http://www.kde.org/kdepriv" xmlns:mime="http://www.freedesktop.org/standards/shared-mime-info">
 <info>
  <metadata owner="http://www.kde.org">
   <kde_places_version>4</kde_places_version>
   <withBaloo>true</withBaloo>
   <GroupState-Remote-IsHidden>true</GroupState-Remote-IsHidden>
   <GroupState-RecentlySaved-IsHidden>true</GroupState-RecentlySaved-IsHidden>
  </metadata>
 </info>
{items}</xbel>
''')

# Dolphin keeps this in an attribute of an empty folder. The biggest files come first
view, key = data / 'dolphin/view_properties/global', 'user.kde.fm.viewproperties#1'
view.mkdir(parents=True, exist_ok=True)
try:
    if key in os.listxattr(view) or (view / '.directory').exists():
        print('Dolphin: there is a default view already, left as it is')
    else:
        os.setxattr(view, key, b'[Dolphin]\nSortOrder=1\nSortRole=size\nVersion=4\nViewMode=1\n')
except OSError: # a disk without attributes, where Dolphin reads a file
    (view / '.directory').write_text('[Dolphin]\nSortOrder=1\nSortRole=size\nVersion=4\nViewMode=1\n')
