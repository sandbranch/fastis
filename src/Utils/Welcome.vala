/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: the notes shown the very first time Fästis starts, with nothing to load or
 * import. Untouched, they stay on this computer: sync never uploads them, so a new
 * computer does not push them into Nextcloud. Once edited they are ordinary notes.
 */
namespace Jorts.Welcome {

    private struct Note {
        string title;
        string content;
        Jorts.Themes theme;
    }

    private Note[] notes () {
        return {
            Note () {
                title = _("Welcome to Fästis"),
                theme = Jorts.Themes.BANANA,
                content = _("Sticky notes for your desktop. Just write; it is saved as you type.\n\n- ✕ or Ctrl+W puts a note away. It is *not* deleted.\n- The tray icon shows or hides all notes and lists the recent ones.\n- The menu (☰) can lock a note, pin it on top, copy it, or remind you.\n- Deleted notes wait in the tray under Recently deleted.\n- Ctrl+N new note, Ctrl+L title, Ctrl+P preferences.\n\nYou can delete these notes.")
            },
            Note () {
                title = _("Writing"),
                theme = Jorts.Themes.BLUEBERRY,
                content = _("Type `* ` for a list, `[] ` for a checkbox, `1. ` for numbers. Enter continues a list; Enter on an empty item ends it.\n\n- [x] Read this\n- [ ] Click a box to tick it\n\n**Ctrl+B** bold, *Ctrl+I* italic, Ctrl+K link, Ctrl+1 to 3 headings.\n\nCtrl+Shift+↑ and ↓ move lines. Paste or drop a picture to add it. The arrow in the bottom left corner opens more formatting.")
            },
            Note () {
                title = _("Sync with Nextcloud"),
                theme = Jorts.Themes.MINT,
                content = _("Your sticky notes can live in the Nextcloud Notes app, and follow you to every computer and phone.\n\nIn Preferences (Ctrl+P), connect your Nextcloud with an app password. The notes in one category, Stickies, become sticky notes here. Colour, size and position stay on each computer.")
            }
        };
    }

    public Gee.List<NoteData> create () {
        var list = new Gee.ArrayList<NoteData> ();
        foreach (var n in notes ()) {
            var data = new NoteData ();
            data.title = n.title;
            data.content = n.content;
            data.theme = n.theme;
            list.add (data);
        }
        return list;
    }

    /**
     * Welcome texts of earlier versions, still recognised as untouched
     */
    private const string[] EARLIER = {
        "Sticky notes for your desktop. Just write; it is saved as you type.\n\n- ✕ or Ctrl+W puts a note away. It is *not* deleted.\n- The tray icon shows or hides all notes and lists the recent ones.\n- Delete for good: the bin button, or Ctrl+Shift+W.\n- Ctrl+N new note, Ctrl+L title, Ctrl+P preferences.\n\nYou can delete these notes.",
        "Type `* ` for a list, `[] ` for a checkbox, `1. ` for numbers. Enter continues a list; Enter on an empty item ends it.\n\n- [x] Read this\n- [ ] Click a box to tick it\n\n**Ctrl+B** bold, *Ctrl+I* italic, Ctrl+K link, Ctrl+1 to 3 headings.\n\nThe arrow on the bottom bar opens more formatting.",
        "Type `* ` for a list, `[] ` for a checkbox, `1. ` for numbers. Enter continues a list; Enter on an empty item ends it.\n\n- [x] Read this\n- [ ] Click a box to tick it\n\n**Ctrl+B** bold, *Ctrl+I* italic, Ctrl+K link, Ctrl+1 to 3 headings.\n\nCtrl+Shift+↑ and ↓ move lines. The arrow on the bottom bar opens more formatting."
    };

    /**
     * True for a welcome note nobody has changed
     */
    public bool is_untouched (string title, string content) {
        foreach (var n in notes ()) {
            if (n.title != title) {continue;}
            if (n.content == content) {return true;}
            foreach (unowned string earlier in EARLIER) {
                if (_(earlier) == content || earlier == content) {return true;}
            }
        }
        return false;
    }
}
