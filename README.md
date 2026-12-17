# Fästis

Colourful sticky notes for the desktop, for David's own use. Based on Jorts
(see Credits), with our own changes on branch `sandbranch`:

- Close a note without deleting it (the ✕ top right, Ctrl+W, Alt+F4).
  Delete is the bin or Ctrl+Shift+W.
- A tray icon: show or hide all notes, new note, the 6 most recent notes, quit.
- Notes come back where you left them, through a small GNOME Shell extension
  (`gnome-shell-extension/`, installed as `fastis-positions@sandbranch.github.io`).
  On Wayland apps cannot place their own windows.
- libadwaita instead of Granite, so it follows the desktop's style, with CSS
  that keeps notes crisp when unfocused.
- Start at login through a plain XDG autostart entry.
- Linux only, packaged as a .deb (see `sandbranch/fastis-debs`).

- Notes are Markdown: one `.md` file per note.
- Two-way sync with Nextcloud Notes (Preferences): the notes in one category
  (default `Stickies`) are the sticky notes. Colour, size and position stay on
  each computer. If a note was changed on both sides, both versions are kept.

- Markdown, lightly formatted as you write: bold looks bold, checkboxes are
  real boxes you click, Markdown characters are dimmed. Ctrl+B, I, K, E,
  Ctrl+1 to 3, Ctrl+Shift+7, 8, 9 and X; `* ` starts a list and `[] ` a
  checkbox; Enter continues a list. More in a fold-out bar (the arrow on the
  bottom bar). See `docs/formatting-review.md`.

App ID `io.github.sandbranch.Fastis`. Files, in
`~/.local/share/io.github.sandbranch.Fastis/`:

- `notes/<id>.md`: the text of each note. Deleted notes move to `notes/deleted/`.
- `state.json`: title, colour, size, position and sync state of each note.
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
```

Needs valac, GTK 4, libadwaita 1, libgee 0.8, json-glib, libsoup 3 and
libsecret.

`fastis-debs/test-sync` tests the sync end to end against a throwaway
Nextcloud in docker.

## Branches

- `main`: upstream Jorts as mirrored (`sandbranch/jorts-upstream`).
- `sandbranch`: Fästis, our commits on top of upstream.

## Credits

- Fästis is based on [Jorts](https://codeberg.org/elly-code/jorts) by Lains,
  Stella and Charlie (teamcons), the ellie_Commons community and the Jorts
  contributors, GPL-3.0-or-later. The note colour palette and most of the
  note window come from Jorts.
- Redacted Script font (scribbly mode): SIL Open Font License 1.1, see
  `data/fonts/OFL.txt`.

## Licence

GPL-3.0-or-later, see `LICENSE`.
