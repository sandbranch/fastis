# Fästis

Colourful sticky notes for the desktop, for David's own use. Based on Jorts
(see Credits), with our own changes on branch `sandbranch`:

- Close a note without deleting it (the ✕ top right, Ctrl+W, Alt+F4).
  Delete is the bin or Ctrl+Shift+W.
- A tray icon: show or hide all notes, new note, new note from the clipboard,
  the 6 most recent notes, Recently deleted (choose one to bring it back),
  sync status, preferences, quit.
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
  checkbox; Enter continues a list. More in a fold-out bar (the arrow in the
  bottom left corner). See `docs/formatting-review.md`. Ctrl+Shift+Up and Down move
  lines; a list item takes its sub-items along.
- Pictures: paste one (a screenshot, an image copied in a browser, picture
  files copied in the file manager), drop it on a note, or use the picture
  button in the fold-out bar. It shows under its own `![](...)` line, as wide
  as the note. Synced pictures go to the note's attachment folder on
  Nextcloud (Notes 4.12.3 or later), the same place the Notes web app and
  Nextcloud Text keep theirs; pictures added there come down here.
  Hover over a picture, or click it, for four corner handles: drag one to
  resize it. The width is kept in the line as `![|300](...)` (Obsidian's
  convention, ignored by other apps); a picture is never larger than its note.
  Its link shows, small, only while the cursor is on its line. Clicking a
  picture opens a small bar: left, centre or right (kept as `|center` or
  `|right` after the width), original size, and remove (one step; Ctrl+Z
  brings it back).
- A character card (Ω in the fold-out bar): arrows, maths signs, Greek
  letters, marks, quotes, currencies, superscript and subscript, recently
  used first.
- Superscript and subscript as Unicode characters (x², H₂O, Fe³⁺), which show
  everywhere and sync as plain text: Ctrl+Shift+P or Ctrl+Shift+B turns the
  character before the cursor; pressed again, it comes back. Kaomoji are a
  section of their own in the emoji picker.

- In each note's menu: lock it against changes (Ctrl+J; a padlock shows on the
  note), pin it on top and on every workspace (needs the GNOME Shell
  extension), duplicate it, and set a reminder (a notification, and the note
  comes up). Notes shared read-only on Nextcloud are locked.
- GNOME's Activities search finds notes (a search provider).
- A desktop-wide key to show or hide all notes: Preferences, through the
  GlobalShortcuts portal, or `fastis --toggle` on a custom keyboard shortcut.
- Spell checking (Preferences; off by default) with the installed hunspell
  dictionaries; the language is in the right-click menu.
- Ideas taken from other note apps: `docs/ideas-from-other-apps.md`.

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
- App icon: from [Sticky Notes](https://github.com/vixalien/sticky), copyright
  2023 Angelo Verlain and Chris Davis, MIT licence, see
  `data/icons/MIT-sticky-icon.txt`.
- Redacted Script font (scribbly mode): SIL Open Font License 1.1, see
  `data/fonts/OFL.txt`.

## Licence

GPL-3.0-or-later, see `LICENSE`.
