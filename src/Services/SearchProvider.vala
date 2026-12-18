/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: finds notes from GNOME's Activities search. GNOME Shell reads
 * data/fastis.search-provider.ini and asks Fästis over D-Bus while you type. Every word
 * typed must appear in a note's title or text; hidden notes are found too, and choosing
 * one brings it up.
 */
[DBus (name = "org.gnome.Shell.SearchProvider2")]
public class Jorts.SearchProvider : Object {

    public const string PATH_SUFFIX = "/SearchProvider";
    const int SNIPPET = 80;

    public string[] get_initial_result_set (string[] terms) throws DBusError, IOError {
        return search (terms);
    }

    public string[] get_subsearch_result_set (string[] previous_results, string[] terms) throws DBusError, IOError {
        return search (terms);
    }

    public HashTable<string, Variant>[] get_result_metas (string[] ids) throws DBusError, IOError {
        HashTable<string, Variant>[] metas = {};
        foreach (var id in ids) {
            var note = find (id);
            if (note == null) {continue;}
            var meta = new HashTable<string, Variant> (str_hash, str_equal);
            meta["id"] = new Variant.string (id);
            var title = note.note_title.strip ();
            meta["name"] = new Variant.string (title != "" ? title : _("Untitled note"));
            meta["description"] = new Variant.string (snippet (note.note_content));
            meta["gicon"] = new Variant.string (new ThemedIcon (APP_ID).to_string ());
            metas += meta;
        }
        return metas;
    }

    public void activate_result (string id, string[] terms, uint32 timestamp) throws DBusError, IOError {
        var note = find (id);
        if (note != null) {
            Application.note_manager.show_note (note);
        }
    }

    public void launch_search (string[] terms, uint32 timestamp) throws DBusError, IOError {
        Application.note_manager.show_all ();
    }

    /**
     * The ids of the notes holding every term, most recently used first
     */
    public static string[] search (string[] terms) {
        string[] found = {};
        string[] folded = {};
        foreach (var t in terms) {
            var f = t.strip ().casefold ();
            if (f != "") {folded += f;}
        }
        if (folded.length == 0) {return found;}

        foreach (unowned var note in Application.note_manager.recent (int.MAX)) {
            var haystack = (note.note_title + "\n" + note.note_content).casefold ();
            bool all = true;
            foreach (var f in folded) {
                if (!(f in haystack)) {all = false; break;}
            }
            if (all) {found += note.note_id;}
        }
        return found;
    }

    private static StickyNoteWindow? find (string id) {
        foreach (unowned var note in Application.note_manager.open_notes) {
            if (note.note_id == id) {return note;}
        }
        return null;
    }

    /**
     * The start of the text on one line, without Markdown list and heading marks
     */
    private static string snippet (string content) {
        var parts = new StringBuilder ();
        foreach (var l in content.split ("\n")) {
            var t = l.strip ();
            while (t.has_prefix ("#")) {t = t.substring (1).strip ();}
            if (t.has_prefix ("- [ ] ") || t.has_prefix ("- [x] ")) {t = t.substring (6);}
            else if (t.has_prefix ("- ")) {t = t.substring (2);}
            if (t == "") {continue;}
            if (parts.len > 0) {parts.append (" · ");}
            parts.append (t);
            if (parts.str.char_count () > SNIPPET) {break;}
        }
        var s = parts.str;
        if (s.char_count () > SNIPPET) {
            s = s.substring (0, s.index_of_nth_char (SNIPPET)) + "…";
        }
        return s;
    }
}
