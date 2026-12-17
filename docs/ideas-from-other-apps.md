# Ideas worth borrowing from other Linux note apps

Surveyed 2026-12-17, for David to pick from. Sources were read, not guessed:
the code of Linux Mint's Sticky, Indicator Stickynotes, KNotes, Xpad, Jorts,
Plasma's notes widget, Iotas and Gnote, plus the docs of Zim, Joplin, Marknote,
Folio, Simplenote, the Nextcloud Notes API and GNOME/Mutter. Things Fästis
already has are left out.

Background: KNotes is unmaintained since KDE 24.08 (KDE points to Marknote),
Notejot is archived, and upstream Jorts deliberately keeps only bullet lists.

## Recommended, small

Each of these is a few hours at most and fits "simple and distraction free".

1. **Move a line up or down** with Ctrl+Shift+Up/Down, the fastest way to
   reorder a list (Mint Sticky, `usr/lib/sticky/sticky.py`).
2. **Lock a note** against edits: a lock in the note menu (Indicator
   Stickynotes, Xpad Ctrl+J, KNotes, Gnote). Notes Nextcloud marks `readonly`
   (shared without edit rights) would show as locked too.
3. **Toggle all notes from the command line**: `fastis --toggle` (Xpad has
   `--toggle`, Mint a D-Bus `ShowNotes`). Bind it to any key in GNOME
   Settings → Keyboard → Custom Shortcuts; no portal needed.
4. **Recently deleted in the tray**: deleted notes already wait in
   `notes/deleted/`; this adds the way back (Iotas has an Undo toast, Folio a
   trash can).
5. **New note from the clipboard**, in the tray menu (Mint's `NewNote` takes
   text, Xpad has `--new-from-file`).
6. **Duplicate a note** (Mint). Also covers what templates are used for.

## Worth it, medium

7. **Pin a note: always on top and on every workspace** (KNotes, Xpad, Mint,
   Indicator Stickynotes). On Wayland an app cannot do this itself, but
   Fästis' positions extension can: Mutter's `Meta.Window` has `make_above`
   and `stick`. The work is telling the extension which notes are pinned.
8. **Search from GNOME's overview**: a GNOME Shell search provider, so typing
   in Activities finds notes (Iotas, Folio). Search without a notes window.
9. **Reminders**: "remind me at 15:00" on a note, shown as a desktop
   notification (KNotes, Joplin). Fästis already runs in the tray all day.
10. **A proper global shortcut** through the GlobalShortcuts portal, which
    GNOME supports since 48, instead of the custom shortcut of item 3.
11. **Spell checking** with libspelling (in Ubuntu), as Mint, Iotas and
    tomboy-ng have. It needs the text view to become a GtkSourceView.
12. **Note colour synced through Nextcloud.** The Notes API has no field for
    it. Cleanest way found: a sub-category per colour (`Stickies/Yellow`),
    which every client keeps but shows as folders. Alternatives (front matter
    in the text, WebDAV properties) are fragile. Open question for David.

## Smaller touches, if wanted

- New notes get a colour you haven't seen lately (upstream Jorts 26.12 draws
  from a shuffled bag; Fästis has the bag already, check it is used).
- Translucent notes (Plasma's notes widget).
- Automatic local backups with a limit (Mint), for people without sync.
- Formatting bar that appears on hover (Xpad's autohide toolbar). Probably
  more distracting than the click, so not recommended.

## Skip

- Notes below all windows ("desktop mode"): Mutter has no "below" for
  extensions; Mint's option only sticks notes to all workspaces.
- Roll up a note to its title bar: no shade in Mutter; would be faked.
- Links between notes, backlinks, daily notes, templates: wiki territory.
- Word count, sending by e-mail, note expiry, importing other apps' formats.
- Extra checkbox states (Zim's `[>]` etc.): no other Markdown client reads
  them.
- Images, PDF export, TODO highlighting: too much for a sticky note.
