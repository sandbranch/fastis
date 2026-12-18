/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/**
 * The buffer of a note.
 *
 * sandbranch: Jorts' list-prefix handling lived here; lists are Markdown now and
 * handled by Jorts.TextView with the rules in Utils/Markdown.vala.
 */
public class Jorts.TextBuffer : GtkSource.Buffer {

    construct {
        // sandbranch: a GtkSource buffer only so libspelling can check it. No colour scheme
        // (the note's theme colours the text) and no bracket matching (checkboxes).
        style_scheme = null;
        highlight_syntax = false;
        highlight_matching_brackets = false;
    }

    /**
     * The text of one line, without its line break
     */
    public string line_text (int line) {
        Gtk.TextIter start, end;
        get_iter_at_line (out start, line);
        end = start;
        if (!end.ends_line ()) {end.forward_to_line_end ();}
        return get_slice (start, end, true);
    }

    /**
     * Replaces the text of one line (not its line break)
     */
    public void replace_line (int line, string text) {
        Gtk.TextIter start, end;
        get_iter_at_line (out start, line);
        end = start;
        if (!end.ends_line ()) {end.forward_to_line_end ();}
        this.delete (ref start, ref end);
        get_iter_at_line (out start, line);
        insert (ref start, text, -1);
    }

    /**
     * Replaces characters [start, end) of the whole text
     */
    public void replace_range (int start, int end, string text) {
        Gtk.TextIter a, b;
        get_iter_at_offset (out a, start);
        get_iter_at_offset (out b, end);
        this.delete (ref a, ref b);
        get_iter_at_offset (out a, start);
        insert (ref a, text, -1);
    }

    /**
     * Applies edits made against the current text, last first so offsets stay right
     */
    public void apply_edits (Md.Edit[] edits) {
        for (var i = edits.length - 1; i >= 0; i--) {
            replace_range (edits[i].start, edits[i].end, edits[i].text);
        }
    }

    public string[] lines () {
        return text.split ("\n");
    }

    public int cursor_line (out int column) {
        Gtk.TextIter it;
        get_iter_at_mark (out it, get_insert ());
        column = it.get_line_offset ();
        return it.get_line ();
    }
}
