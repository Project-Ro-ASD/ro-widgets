# systemd kullanıcı birimleri klasörü; systemd-rpm-macros'a bağımlı olmamak için elle tanımlı (CI konteynerinde yok)
%global ro_userunitdir %{_prefix}/lib/systemd/user
# QML files keep their build time: with the default clamp every build of a day gets the same mtime and
# plasmashell keeps running the old compiled QML from ~/.cache/plasmashell/qmlcache after an update.
%global clamp_mtime_to_source_date_epoch 0

Name:           ro-widgets
Version:        %{?ro_version}%{!?ro_version:0.9.5}
Release:        1%{?dist}
Summary:        Ro Desktop Plasma widgets
License:        GPL-3.0-or-later AND GPL-2.0-or-later AND LGPL-2.0-or-later AND CC-BY-SA-4.0
URL:            https://github.com/Project-Ro-ASD/ro-widgets
Source0:        %{name}-%{version}.tar.gz
BuildArch:      noarch

# Widget'lara özgü çeviriler (<widget>/po/*.po) derlenir; Kickoff'tan gelen metinler KDE'nin kataloglarından.
BuildRequires:  gettext
BuildRequires:  python3

Requires:       plasma-workspace
# Dolphin/masaüstü sağ tık menüsü (Ro Launcher kategorisine ekle): Python betiği, kdialog, busctl
Requires:       python3
Requires:       kdialog
Requires:       systemd

%description
Plasma widgets of Ro Desktop. ro-launcher is the application launcher of the Ro panel;
Ro-Theme uses it when it is installed and falls back to Kickoff otherwise.

%prep
%autosetup

%build
# <widget>/po/<dil>.po -> locale/<dil>/LC_MESSAGES/plasma_applet_<kimlik>.mo
for dir in */; do
  dir="${dir%/}"
  [ -f "$dir/metadata.json" ] && [ -d "$dir/po" ] || continue
  id="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$dir/metadata.json")"
  for po in "$dir"/po/*.po; do
    lang="$(basename "$po" .po)"
    install -d "locale/$lang/LC_MESSAGES"
    msgfmt -c -o "locale/$lang/LC_MESSAGES/plasma_applet_$id.mo" "$po"
  done
done
python3 tools/desktop-i18n.py ro-launcher/po ro-launcher/servicemenu/ro-launcher-add-to-category.desktop \
  ro-launcher-add-to-category.desktop

%install
# Her üst düzey widget klasörü (metadata.json içeren) bir plasmoid paketidir; kimliği metadata'dan.
for dir in */; do
  dir="${dir%/}"
  [ -f "$dir/metadata.json" ] || continue
  id="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "$dir/metadata.json")"
  install -d "%{buildroot}%{_datadir}/plasma/plasmoids/$id"
  cp -a "$dir/metadata.json" "$dir/contents" "%{buildroot}%{_datadir}/plasma/plasmoids/$id/"
  # Widget simgeleri hicolor'a: her ikon temasının yedeği, panel ve widget seçici adıyla bulur.
  for icon in "$dir"/icons/*.svg; do
    [ -f "$icon" ] || continue
    install -Dm0644 "$icon" "%{buildroot}%{_datadir}/icons/hicolor/scalable/apps/$(basename "$icon")"
  done
done
if [ -d locale ]; then
  install -d "%{buildroot}%{_datadir}/locale"
  cp -a locale/. "%{buildroot}%{_datadir}/locale/"
fi
install -Dm0755 ro-launcher/servicemenu/ro-launcher-add-to-category \
  "%{buildroot}%{_libexecdir}/ro-widgets/ro-launcher-add-to-category"
# Sağ tık girdisinin şablonu: doğrudan kio/servicemenus'a kurulmaz, ro-launcher-servicemenu launcher kullanılırken kullanıcıya kopyalar
install -Dm0644 ro-launcher-add-to-category.desktop \
  "%{buildroot}%{_datadir}/ro-widgets/servicemenu/ro-launcher-add-to-category.desktop"
install -Dm0755 ro-launcher/servicemenu/ro-launcher-servicemenu \
  "%{buildroot}%{_libexecdir}/ro-widgets/ro-launcher-servicemenu"
# Kullanıcı birimleri: oturum açılışında ve Plasma panel/masaüstü ayarı değişince girdiyi senkronla (tüm kullanıcılar için etkin)
install -Dm0644 ro-launcher/systemd/ro-launcher-servicemenu.service \
  "%{buildroot}%{ro_userunitdir}/ro-launcher-servicemenu.service"
install -Dm0644 ro-launcher/systemd/ro-launcher-servicemenu.path \
  "%{buildroot}%{ro_userunitdir}/ro-launcher-servicemenu.path"
install -d "%{buildroot}%{ro_userunitdir}/default.target.wants"
ln -s ../ro-launcher-servicemenu.service "%{buildroot}%{ro_userunitdir}/default.target.wants/ro-launcher-servicemenu.service"
ln -s ../ro-launcher-servicemenu.path "%{buildroot}%{ro_userunitdir}/default.target.wants/ro-launcher-servicemenu.path"
%find_lang plasma_applet_org.ro.launcher
%find_lang plasma_applet_org.ro.controlcenter
%find_lang plasma_applet_org.ro.clock
%find_lang plasma_applet_org.ro.weather
cat plasma_applet_org.ro.controlcenter.lang >> plasma_applet_org.ro.launcher.lang
cat plasma_applet_org.ro.clock.lang >> plasma_applet_org.ro.launcher.lang
cat plasma_applet_org.ro.weather.lang >> plasma_applet_org.ro.launcher.lang

%files -f plasma_applet_org.ro.launcher.lang
%{_datadir}/plasma/plasmoids/org.ro.launcher
%{_datadir}/plasma/plasmoids/org.ro.controlcenter
%{_datadir}/plasma/plasmoids/org.ro.clock
%{_datadir}/plasma/plasmoids/org.ro.weather
%{_datadir}/icons/hicolor/scalable/apps/ro-start.svg
%dir %{_libexecdir}/ro-widgets
%{_libexecdir}/ro-widgets/ro-launcher-add-to-category
%{_libexecdir}/ro-widgets/ro-launcher-servicemenu
%{_datadir}/ro-widgets
%{ro_userunitdir}/ro-launcher-servicemenu.service
%{ro_userunitdir}/ro-launcher-servicemenu.path
%{ro_userunitdir}/default.target.wants/ro-launcher-servicemenu.service
%{ro_userunitdir}/default.target.wants/ro-launcher-servicemenu.path

%changelog
* Tue Dec 22 2026 Project Ro-ASD - 0.9.5-1
- ro-control-center, ro-launcher: text and icons on the accent colour are readable again in the
  light theme (they were always black), and stay readable with any accent colour

* Tue Dec 22 2026 Project Ro-ASD - 0.9.4-1
- ro-launcher: Tab and Shift+Tab move between the sections in every layout
- ro-control-center: buttons and sliders have accessible names

* Tue Dec 22 2026 Project Ro-ASD - 0.9.3-1
- ro-launcher: a very long button label no longer pushes the rest of the panel off the screen

* Mon Dec 21 2026 Project Ro-ASD - 0.9.2-1
- ro-control-center: remove a paired device from the Bluetooth page (ro-widgets#104)
- ro-launcher, ro-control-center: missing Turkish texts

* Sun Dec 20 2026 Project Ro-ASD - 0.9.1-1
- ro-launcher: Restart and Shut Down go straight to KDE's confirmation screen (no second
  confirmation in the power menu)

* Sun Dec 20 2026 Project Ro-ASD - 0.9.0-1
- ro-launcher: layout setting (rorc [Launcher] layout) with seven layouts: Ro (new
  default), Classic (previous Ro launcher), KDE Kickoff, category rail, category chips,
  cards and compact; category chips on the Ro layout's All Applications view
- ro-launcher: redesigned power menu; accent hover with a single highlight; Dolphin
  service menu items under a "Ro Launcher" submenu
- ro-control-center: Classic, Tiles, Ring and Panel layouts polished; readable text on
  accent fills in all widgets; hover double-trigger fixes

* Sun Dec 20 2026 Project Ro-ASD - 0.8.6-1
- ro-weather: source attribution moved to the top right; popup spacing tidied
- ro-launcher: power menu hover no longer flickers (colours animate, scale 1.02)
- ro-control-center: clicking the keyboard layout switches to the next layout when
  there are three or fewer; otherwise, or with rorc [ControlCenter] keyboardClick=page,
  the layout list opens

* Sat Dec 19 2026 Project Ro-ASD - 0.8.5-1
- ro-launcher: power menu capsules turn soft accent on hover, full accent while pressed
- ro-control-center: popup battery row always shows percentage and time or charge state

* Sat Dec 19 2026 Project Ro-ASD - 0.8.4-1
- Ro Weather: current weather is handed to the Ro lock screen
  (~/.config/ro-weather-lockscreenrc); new "Show on the lock screen" option, on by default
- Ro Weather: old BBC locations such as "Ankara, Turkey, TR" now convert to Open-Meteo

* Fri Dec 18 2026 Project Ro-ASD - 0.8.3-1
- Ro Weather: data from Open-Meteo; the Plasma 6.8 weather engine has no
  providers left, so the widget stayed on a spinner (#89). Old BBC locations
  are converted once; error text and Retry instead of an endless spinner
- Ro Weather: Open-Meteo attribution line; city search in its settings
- Ro Control Center: idle timers only run while needed
- RoTokens: secondary colour read on theme change instead of every 3 s

* Wed Dec 16 2026 Project Ro-ASD - 0.8.2-1
- Ro Launcher: rapid panel config writes no longer stop the service-menu
  watcher (start-limit-hit)
- Ro Control Center: shows the Ethernet state when there is no wireless device
- Ro Control Center: the Bluetooth page header stays at the top when there is
  no Bluetooth adapter

* Wed Dec 16 2026 Project Ro-ASD - 0.8.1-1
- Ro Launcher: default favorites no longer list apps removed from the image
- Ro Clock: "Add event" is hidden when KOrganizer is not installed

* Sun Dec 13 2026 Project Ro-ASD - 0.7.5-1
- Ro Weather: humidity, wind (km/h) and pressure boxes, today's high and
  low, a range bar for each forecast day and larger forecast icons
- Cards and tiles in the launcher, Control Center, clock and weather use
  the second color derived from the accent (Ro gray toned toward it), so
  they follow the accent when it changes

* Sun Dec 13 2026 Project Ro-ASD - 0.7.4-1
- Ro Launcher (Modern): an All Applications button at the bottom of the
  start page; the power menu grows with longer button labels
- Ro Control Center: the network tile and page say "Connected by cable"
  on a wired connection instead of "Not connected"
- Ro Control Center: four titles that were missing from KDE's catalogues
  are translated

* Sun Dec 13 2026 Project Ro-ASD - 0.7.3-1
- Ro Launcher (Modern): Recent Files card below the favourites with the
  last three documents; click opens, right click shows KDE's menu, part of
  keyboard navigation, can be turned off in the settings
- Ro Clock: world clocks; cities chosen in the settings show their time,
  day and offset in a card below Upcoming

* Sun Dec 13 2026 Project Ro-ASD - 0.7.2-1
- Ro Launcher (Modern): the power menu works from the keyboard; arrows and
  Tab move between its buttons, Enter or Space runs the selected one
- Ro Launcher (Modern): Left from the first column of all apps moves to the
  side tabs; Up and Down switch tabs, Right returns to the grid

* Sun Dec 13 2026 Project Ro-ASD - 0.7.1-1
- Ro Launcher (Modern): favourites reorder by drag and drop with a drop
  line, and an app dropped on a custom category card is added to it
- Ro Launcher (Modern): full keyboard navigation; arrows move a focus ring
  through favourites, categories and all apps, Tab switches sections, Enter
  launches, Menu or Shift+F10 opens the context menu, Escape returns to search

* Sat Dec 12 2026 Project Ro-ASD - 0.7.0-1
- New Ro Weather widget (org.ro.weather): current conditions and a four day
  forecast from KDE's weather engine in a fixed-size card, °C or °F
- Ro Control Center: "Now playing" card on the home page with previous,
  play/pause and next; the popup keeps its height when a player appears
- Ro Control Center: Audio page lists applications playing audio with their
  own volume, plus a microphone row; Display page shows one brightness
  slider per screen; Bluetooth devices show their battery level
- Ro Control Center: Disks & Devices follows hotplug and safe removal powers
  the drive off; quick section changes no longer leave a page half-animated
- Ro Clock: optional date line in the panel, automatic or fixed font size,
  seconds and first day of the week settings
- Ro Control Center: in the Classic and Panel layouts a tray icon opens its
  own tab; the edit pencil shows only on the classic home page; failed mount
  or safe removal shows KDE's reason; Night Light turns back on after Ro
  paused it; no "Battery health 0%" for batteries without that data; a
  plugged-in battery says Fully Charged or Not Charging; no error while the
  keyboard layout is unknown
- Ro Control Center (Turkish): the theme tile says "Koyu renk" / "Açık renk"
- Ro Clock: the font settings apply again, and the panel clock catches up
  within seconds after resume from suspend
- Translations for the new strings

* Sat Dec 12 2026 Project Ro-ASD - 0.6.5-1
- Ro Control Center: the tile list is removed from the settings window; tiles
  are ordered and hidden from the Quick Settings edit mode

* Sat Dec 12 2026 Project Ro-ASD - 0.6.4-1
- Ro Control Center: notification bodies are rendered as rich text instead
  of showing the raw <?xml?><html> wrapper, and full-colour app icons keep
  their colours; Notifications, Disks & Devices, KDE Connect, Vaults,
  Display Configuration and Input Method can be added to the panel from
  the edit mode

* Sat Dec 12 2026 Project Ro-ASD - 0.6.3-1
- Ro Control Center: panel icon tooltips open in Plasma's tooltip window
  above the panel instead of covering the neighbouring icons; the edit mode
  starts with a small copy of the panel where icons are dragged into place,
  hidden with the corner badge and brought back from the row below

* Sat Dec 12 2026 Project Ro-ASD - 0.6.2-1
- Ro Control Center: the edit mode also arranges the panel icons (drag to
  reorder, minus to hide, plus to bring back); the panel row follows that
  order; the Done button is flat like the other header buttons and the
  edited tiles line up with the rows below

* Sat Dec 12 2026 Project Ro-ASD - 0.6.1-1
- Ro Control Center: the pencil turns Quick Settings into an edit mode;
  tiles are reordered by drag and drop, hidden with minus and brought back
  from Hidden tiles
- Packaging: files keep their own mtime, so plasmashell reloads updated QML
  instead of the copy in its qmlcache

* Sat Dec 12 2026 Project Ro-ASD - 0.6.0-1
- Ro Control Center: pencil button in the Quick Settings header opens the
  settings; the settings list every tile to show, hide or reorder; with an
  odd number of tiles the last one spans both columns; rows stay aligned
  while the tiles scroll; inside the Ro tray the icons use the tray's cells
- Ro Clock: the popup keeps its size (six weeks, four-row Upcoming list that
  scrolls); Previous, Today and Next share one flat button style

* Sat Dec 12 2026 Project Ro-ASD - 0.5.0-1
- Ro Control Center can live inside the Ro system tray (TEP-15 unified
  tray): it is a notification-area plasmoid, and the Classic, Tiles and Ring
  home pages show the tray's "Diğer uygulamalar" section at the bottom

* Sat Dec 12 2026 Project Ro-ASD - 0.4.1-1
- Ro Control Center: Tiles home gains an Airplane Mode tile and leaves no
  empty cell; Ring home dims the unselected arc

* Sat Dec 12 2026 Project Ro-ASD - 0.4.0-1
- New widget Ro Clock (org.ro.clock): panel clock with a calendar popup,
  navy date header, ISO week numbers, holiday and event marks and an
  Upcoming card (TEP-04 B1+B3); Turkish translation included
- Ro Clock: the calendar fills the popup frame instead of sitting in it as
  a second bordered card; the Upcoming card uses the glass surface
- Ro Control Center: network list signal icons are monochrome

* Thu Dec 10 2026 Project Ro-ASD - 0.3.0-1
- Ro Control Center: status pages (network, Bluetooth, audio, display, power,
  keyboard) as quick settings tiles that open their own section with a slide
  transition; tray icons open their section directly
- Ro Control Center: home styles (Classic, Tiles, Ring) on the tray layout;
  only the tiles scroll, the power row and sliders stay in place
- Ro Control Center: Night Light toggle takes effect immediately
- Ro Control Center: clipboard history is kept even when the KDE clipboard
  item is not in the panel

* Tue Dec 08 2026 Project Ro-ASD - 0.2.1-1
- ro-launcher: opens and closes smoothly when Super is pressed repeatedly.

* Tue Nov 03 2026 Project Ro-ASD - 0.2.0-1
- New widget: Ro Control Center (org.ro.controlcenter), quick settings with
  four layouts (Classic, Cards, Ring, Panel): network with Wi-Fi password,
  Bluetooth with pairing, audio, display, power (remaining time, battery
  health, sleep block), keyboard layout and backlight, clipboard, and links to
  System Settings. Built on KDE's own QML modules; 61 languages.
- ro-launcher: show the full name in a tooltip when it does not fit.
- RoTokens synced with Ro-Theme 2.0.3.

* Fri Oct 23 2026 Project Ro-ASD - 0.1.7-1
- ro-launcher: user categories survive removing and re-adding the widget and
  reapplying the theme (a backup of them is kept in
  ~/.local/share/ro-launcher/state.ini; a new widget restores it).
- The Dolphin and desktop right-click entries ("Add to Ro Launcher Favorites /
  Category...") show only while the launcher is in the user's Plasma layout. The
  entry is no longer installed system wide: a user systemd path unit (enabled for
  every user, active from the next login) copies it to the user's kio/servicemenus
  and removes it again when the launcher is gone.

* Wed Oct 21 2026 Project Ro-ASD - 0.1.6-1
- Panel icon (ro-start): moved a little to the left (the 0.1.5 shift put it
  too far right inside the hovered panel button). Note: the bar on top of the
  hovered launcher button is the Ro task indicator, not part of the icon.

* Wed Oct 21 2026 Project Ro-ASD - 0.1.5-1
- ro-launcher: the profile picture in the header refreshes when it changes
  (it kept the old picture until the panel restarted).
- Panel icon (ro-start): the two arcs no longer merge into a bar at panel
  sizes; the icon is drawn smaller and shifted toward its visual centre.

* Tue Oct 20 2026 Project Ro-ASD - 0.1.4-1
- Home view: the scroll bar only shows when there is something to scroll
  (it showed even when everything fit).
- New setting "Show the + button for new categories" (default on); new
  categories can still be created from an application's context menu.
  Translated into the 62 Kickoff languages.

* Tue Oct 20 2026 Project Ro-ASD - 0.1.3-1
- ro-launcher is translated in the 62 languages Kickoff supports (KDE catalogues
  plus its own for the Ro-only strings and the widget description).
- User categories: own application categories below the favourites (home view,
  and in Places of the classic view) that hold applications, files and folders;
  managed from the header menu; setting "Show custom categories".
- Dolphin and desktop right-click menu: add to a Ro Launcher category or to the
  favourites (service menu, /usr/libexec/ro-widgets).
- Home view: favourites and categories scroll together, the scroll bar sits in
  the popup margin; grid cells share the row width; default popup size follows
  the screen (60% height, 34% width of the available area).
- Fixes: popup colours (search field border, power menu, dialog) no longer read
  black; Remove from Category for files with spaces; power menu hover.

* Tue Oct 20 2026 Project Ro-ASD - 0.1.2-1
- Republished as an immutable release so Ro-Repo can accept it; no
  functional changes since 0.1.1.

* Sat Oct 17 2026 Project Ro-ASD - 0.1.1-1
- ro-launcher ships its own icon, ro-start (the Ro logo rings), installed to
  hicolor; it replaces start-here and the KDE logo fallback.
- Release workflow: build-rpm installs rpm-build, first-release detection and
  asset upload fixed.

* Thu Oct 15 2026 Project Ro-ASD - 0.1.0-1
- First release: ro-launcher, the application launcher of the Ro panel
  (Plasma Kickoff based), imported from the developer's working copy.
- Corner radii from the Ro tokens (RoTokens.qml copied into the widget).
- Popup fits the screen at large scales; tile labels follow the font size.
- noarch release.
