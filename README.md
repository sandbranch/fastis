# Fästis

Sticky notes for the GNOME desktop, kept in step with Nextcloud Notes if you
want them to be.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://sandbranch.github.io/fastis/assets/desktop-dark.webp">
  <img src="https://sandbranch.github.io/fastis/assets/desktop-light.webp" alt="Five sticky notes on a GNOME desktop: a Saturday checklist with two items ticked off, a sketch of a hallway shelf with its measurements, a soup recipe, a locked note with the guest Wi-Fi password, and a pink note for a dentist appointment.">
</picture>

Fästis began as a copy of [Jorts](https://codeberg.org/elly-code/jorts) with
three things I kept missing: closing a note without throwing it away, one
icon that brings every note back, and the notes living on my own Nextcloud,
where my phone can read them. It grew from there.

Website: <https://sandbranch.github.io/fastis/>

## Install

On Ubuntu 26.04, paste this into a terminal:

```sh
curl -fsSL https://sandbranch.github.io/fastis/install.sh | sh
```

The script downloads the newest `.deb` from the
[releases](https://github.com/sandbranch/fastis/releases/latest), installs
it with `sudo apt install` (so it asks for your password), and turns on the
small GNOME Shell extension that puts notes back where you left them. Log
out and back in once, and you're done. It is short; you can
[read it first](https://sandbranch.github.io/fastis/install.sh).

By hand: download the `.deb` from the latest release, then

```sh
sudo apt install ./fastis_*_amd64.deb
```

log out and back in, and run
`gnome-extensions enable fastis-positions@sandbranch.github.io`.

To remove it: `sudo apt remove fastis`. Your notes stay where they are (see
below).

Other distributions: build from source. There is no Flatpak, because a
Flatpak can't install the GNOME Shell extension that places the notes.

## What it does

### Notes that stay put

- Closing a note (the ✕, or Ctrl+W) only hides it. The tray icon brings it
  back, or all of them at once. Deleting is a separate act (the bin, or
  Ctrl+Shift+W), and even a deleted note waits under Recently deleted in the
  tray menu.
- Notes open where you left them. On Wayland an app can't place its own
  windows, so Fästis brings a tiny GNOME Shell extension that does it.
- A pinned note stays above other windows and on every workspace.
- Ctrl+J locks a note so a stray keystroke can't change it. A padlock shows
  while it's locked.
- Groups keep a busy desktop in order. Put a note in a group from its menu;
  in the tray each group is a submenu that shows or hides the whole group.
  The tray lists your most recent notes first, and every note is under All
  notes.

### Writing

Notes are Markdown, but you don't need to know Markdown. Ctrl+B, Ctrl+I and
the rest work as you'd expect; `- ` starts a list and `[] ` a checkbox you
can tick with the mouse; Enter carries a list on. The marks stay in the text,
faded, so the note is plain text anywhere else.

The arrow in the bottom left corner folds out a second row of buttons:
headings, numbered lists, links, pictures, clearing ticked items, today's
date, and a card of characters (arrows, ±, Greek letters, €, and x² or H₂O
for the chemists). Ctrl+Shift+P and Ctrl+Shift+B raise or lower the
character before the cursor.

Paste a screenshot, or a picture copied from a browser, straight into a
note. Drag a corner to resize it; it never grows wider than the note. Click
it to centre it, move it right, or remove it.

### Getting at your notes

- GNOME's Activities search finds notes by what's in them.
- One shortcut shows or hides every note. Set it in Preferences, or bind
  `fastis --toggle` yourself.
- A reminder, from a note's menu, sends a notification at the time you pick
  and brings the note forward.
- Spell checking with your installed hunspell dictionaries, if you turn it on.
- Ctrl+H scribbles out the text of every note you aren't typing in, for when
  someone is reading over your shoulder.

### Nextcloud

Connect in Preferences with an app password. Only the notes in one category
(Stickies, unless you pick another) become sticky notes, so a big Notes
collection doesn't flood your desktop. Text and pictures sync both ways;
colour, size and position stay on each computer. A group is a subcategory
(group Work is Stickies/Work), so groups sync too. If a note changed in both
places, you get both versions instead of losing one. Notes shared with you
read-only arrive locked.

The sync has an end-to-end test that runs Fästis against a throwaway
Nextcloud 35 with the Notes app, shared notes and pictures included.

## Worth knowing first

- It's made for GNOME. Positions and pinning need the bundled extension, and
  the tray icon needs AppIndicator support: Ubuntu has it built in; on other
  GNOME systems install the AppIndicator extension.
- The `.deb` is built and tested on Ubuntu 26.04 only.
- Colours don't sync. Nextcloud Notes has nowhere to keep them.
- It's a sticky-notes app that syncs, not a whole Nextcloud Notes client:
  notes in other categories stay on the server.

## Where your notes live

App ID `io.github.sandbranch.Fastis`. Files, in
`~/.local/share/io.github.sandbranch.Fastis/`:

- `notes/<id>.md`: the text of each note. Deleted notes move to
  `notes/deleted/`, with their title, colour and so on in `<id>.json` beside them.
- `state.json`: title, colour, size, position, lock, pin, reminder and sync
  state of each note.
- `sync.json`: deletions not yet sent to Nextcloud (while offline).

The Nextcloud app password is kept in the keyring. On first start, notes from
Jorts (`page.codeberg.elly_code.jorts`, .deb or Flatpak) are copied over if
Fästis has none yet, and converted to Markdown; Jorts' file is kept as
`saved_state.json.jorts-backup`.

## Building

```sh
meson setup build --prefix=/usr
ninja -C build
meson test -C build
sudo ninja -C build install
```

Needs valac, meson, GTK 4, libadwaita 1, GtkSourceView 5, libspelling,
libgee 0.8, json-glib, libsoup 3 and libsecret.

## Branches

- `main`: upstream Jorts, as it is on Codeberg.
- `sandbranch`: Fästis, our commits on top of upstream.

## Credits

- Fästis is based on [Jorts](https://codeberg.org/elly-code/jorts) by Lains,
  Stella and Charlie (teamcons), the ellie_Commons community and the Jorts
  contributors, GPL-3.0-or-later. The note colour palette and most of the
  note window come from Jorts.
- App icon: from [Sticky Notes](https://github.com/vixalien/sticky), copyright
  2023 Angelo Verlain and Chris Davis, MIT licence, see
  `data/icons/MIT-sticky-icon.txt`.
- Redacted Script font (scribbly mode): SIL Open Font License 1.1, see
  `data/fonts/OFL.txt`.
- The screenshots show the "Blobs" wallpaper from
  [GNOME Backgrounds](https://gitlab.gnome.org/GNOME/gnome-backgrounds),
  CC BY-SA 3.0, so the screenshots are CC BY-SA 3.0 too.

## Licence

GPL-3.0-or-later, see `LICENSE`.
