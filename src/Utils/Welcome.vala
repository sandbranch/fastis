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
                content = _("Sticky notes for your desktop. Just write; everything is saved as you type.\n\n- ✕ or Ctrl+W puts a note away. It is not deleted.\n- The tray icon shows or hides all notes, and lists the recent ones.\n- To delete a note for good: the bin button, or Ctrl+Shift+W.\n- Notes come back where you left them.\n\nYou can delete these notes.")
            },
            Note () {
                title = _("Shortcuts"),
                theme = Jorts.Themes.BLUEBERRY,
                content = _("- Ctrl+N: new note\n- Ctrl+W: put the note away\n- Ctrl+L: edit the title\n- Shift+F12: bullet list\n- Ctrl+.: emoji\n- Ctrl+M: monospace\n- Ctrl++ and Ctrl+-: zoom\n- Ctrl+H: scribble notes you are not looking at\n- Ctrl+T: hide the bottom bar\n- Ctrl+P: preferences")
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
     * True for a welcome note nobody has changed
     */
    public bool is_untouched (string title, string content) {
        foreach (var n in notes ()) {
            if (n.title == title && n.content == content) {
                return true;
            }
        }
        return false;
    }
}
