/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: the Markdown rules of Fästis, as plain string functions (GLib only, no GTK)
 * so they can be unit tested. See docs/formatting-review.md.
 *
 * What Fästis writes is always the form every Nextcloud Notes client reads the same way:
 * "- " bullets, "- [ ] " checkboxes, "1. " numbers, "**bold**", "*italic*", "~~strike~~".
 *
 * Offsets are in characters, not bytes, like Gtk.TextIter offsets.
 */
namespace Jorts.Md {

    public enum Kind {
        NONE,
        BULLET,
        TASK,
        NUMBER,
        QUOTE
    }

    /**
     * The start of a list or quote line: indent + marker, then the text
     */
    public struct Item {
        public Kind kind;
        public string indent;    // leading spaces
        public string marker;    // "- ", "- [ ] ", "12. ", "> "
        public int number;       // NUMBER only
        public bool done;        // TASK only
        public string rest;      // the text after the marker

        public int prefix_length () {
            return indent.char_count () + marker.char_count ();
        }
    }

    /**
     * One change to a text: replace characters [start, end) by text
     */
    public struct Edit {
        public int start;
        public int end;
        public string text;
    }

    private static Regex? re_task = null;
    private static Regex? re_bullet = null;
    private static Regex? re_number = null;
    private static Regex? re_quote = null;
    private static Regex? re_rule = null;

    private void init () {
        if (re_task != null) {return;}
        try {
            re_task = new Regex ("^( *)([-*+]) \\[([ xX])\\] ");
            re_bullet = new Regex ("^( *)([-*+]) ");
            re_number = new Regex ("^( *)([0-9]{1,9})([.)]) ");
            re_quote = new Regex ("^( *)(> ?)");
            re_rule = new Regex ("^ {0,3}([-*_])( *\\1){2,} *$");
        } catch (RegexError e) {
            critical ("Markdown regex: %s", e.message);
        }
    }

    public bool is_rule (string line) {
        init ();
        return re_rule.match (line);
    }

    /**
     * Reads the list or quote marker at the start of a line. A horizontal rule ("- - -",
     * "***") is not a list.
     */
    public Item parse (string line) {
        init ();
        var item = Item () {kind = Kind.NONE, indent = "", marker = "", number = 0, done = false, rest = line};
        if (is_rule (line)) {return item;}

        MatchInfo m;
        if (re_task.match (line, 0, out m)) {
            item.kind = Kind.TASK;
            item.indent = m.fetch (1);
            item.done = m.fetch (3) != " ";
            item.marker = m.fetch (0).substring (item.indent.length);
        } else if (re_bullet.match (line, 0, out m)) {
            item.kind = Kind.BULLET;
            item.indent = m.fetch (1);
            item.marker = m.fetch (0).substring (item.indent.length);
        } else if (re_number.match (line, 0, out m)) {
            item.kind = Kind.NUMBER;
            item.indent = m.fetch (1);
            item.number = int.parse (m.fetch (2));
            item.marker = m.fetch (0).substring (item.indent.length);
        } else if (re_quote.match (line, 0, out m)) {
            item.kind = Kind.QUOTE;
            item.indent = m.fetch (1);
            item.marker = m.fetch (0).substring (item.indent.length);
        } else {
            return item;
        }
        item.rest = line.substring (m.fetch (0).length);
        return item;
    }

    /**
     * Format as you type: called when a space was just typed, with the line's text up to
     * and including that space. Returns what that text should become, or null to leave it.
     *
     *   "* " and "+ "         become "- "       (bullets are always written "- ")
     *   "[] " and "[ ] "      become "- [ ] "   (a checkbox)
     *   "- [] "               becomes "- [ ] "
     *
     * "- ", "1. ", "# " and "> " are already Markdown: they need no change, only styling.
     */
    public string? autoformat (string typed) {
        var indent_end = 0;
        while (indent_end < typed.length && typed[indent_end] == ' ') {indent_end++;}
        var indent = typed.substring (0, indent_end);
        var marker = typed.substring (indent_end);

        switch (marker) {
            case "* ":
            case "+ ":
                return indent + "- ";
            case "[] ":
            case "[ ] ":
            case "- [] ":
            case "* [] ":
            case "* [ ] ":
            case "+ [] ":
            case "+ [ ] ":
                return indent + "- [ ] ";
            default:
                return null;
        }
    }

    /**
     * The marker for the next item when Enter is pressed: same kind, a checkbox starts
     * unticked, numbers count up.
     */
    public string next_marker (Item item) {
        switch (item.kind) {
            case Kind.TASK: return "- [ ] ";
            case Kind.BULLET: return "- ";
            case Kind.NUMBER: return "%d%s ".printf (item.number + 1, item.marker.strip ().substring (item.marker.strip ().length - 1));
            case Kind.QUOTE: return item.marker;
            default: return "";
        }
    }

    /**
     * How far Tab moves a list item: under the text of a bullet ("- "), or of a number ("1. ")
     */
    public int indent_step (Item item) {
        return item.kind == Kind.NUMBER ? 3 : 2;
    }

    /**
     * Renumbers a numbered list after an item was added, removed or moved. lines is the
     * whole text split on "\n"; from is any line of the list. Only the run of numbered
     * lines with the same indent is changed (deeper lines are skipped over, not counted).
     * Returns one edit per line that changes, with offsets into the whole text.
     */
    public Edit[] renumber (string[] lines, int from) {
        Edit[] edits = {};
        if (from < 0 || from >= lines.length) {return edits;}
        var item = parse (lines[from]);
        if (item.kind != Kind.NUMBER) {return edits;}
        var indent = item.indent;

        // Walk up to the first item of this run
        var first = from;
        for (var i = from - 1; i >= 0; i--) {
            var it = parse (lines[i]);
            if (it.kind == Kind.NUMBER && it.indent == indent) {first = i; continue;}
            if (it.kind != Kind.NONE && it.indent.length > indent.length) {continue;}
            if (lines[i].has_prefix (indent + " ") && lines[i].strip () != "") {continue;}
            break;
        }

        var start_number = parse (lines[first]).number;
        var n = start_number;
        for (var i = first; i < lines.length; i++) {
            var it = parse (lines[i]);
            if (it.kind == Kind.NUMBER && it.indent == indent) {
                if (it.number != n) {
                    var offset = line_offset (lines, i) + indent.char_count ();
                    var digits = it.number.to_string ().length;
                    edits += Edit () {start = offset, end = offset + digits, text = n.to_string ()};
                }
                n++;
                continue;
            }
            if (it.kind != Kind.NONE && it.indent.length > indent.length) {continue;}
            if (lines[i].has_prefix (indent + " ") && lines[i].strip () != "") {continue;}
            break;
        }
        return edits;
    }

    /**
     * Character offset where line i starts in the text the lines came from
     */
    public int line_offset (string[] lines, int i) {
        var offset = 0;
        for (var j = 0; j < i; j++) {offset += lines[j].char_count () + 1;}
        return offset;
    }

    /**
     * Ctrl+1, 2, 3: makes a line a heading of that level, or plain text if it already is
     */
    public string toggle_heading (string line, int level) {
        var hashes = 0;
        while (hashes < line.length && line[hashes] == '#') {hashes++;}
        var text = line;
        if (hashes > 0 && (hashes == line.length || line[hashes] == ' ')) {
            text = line.substring (hashes).chug ();
            if (hashes == level) {return text;}
        }
        return string.nfill (level, '#') + " " + text;
    }

    /**
     * Ctrl+Shift+9 and the checkbox button: a plain line or bullet becomes a checkbox, a
     * number becomes a checkbox, a checkbox is ticked or unticked.
     */
    public string toggle_task (string line) {
        var item = parse (line);
        switch (item.kind) {
            case Kind.TASK:
                return item.indent + (item.done ? "- [ ] " : "- [x] ") + item.rest;
            case Kind.BULLET:
            case Kind.NUMBER:
                return item.indent + "- [ ] " + item.rest;
            default:
                var indent_end = 0;
                while (indent_end < line.length && line[indent_end] == ' ') {indent_end++;}
                return line.substring (0, indent_end) + "- [ ] " + line.substring (indent_end);
        }
    }

    /**
     * Bullets on or off for a block of lines: off if every non-empty line is already a
     * bullet (or checkbox), otherwise every non-empty line becomes one.
     */
    public string[] toggle_bullets (string[] lines) {
        var all = true;
        foreach (var l in lines) {
            var k = parse (l).kind;
            if (l.strip () != "" && k != Kind.BULLET && k != Kind.TASK) {all = false;}
        }
        string[] result = {};
        foreach (var l in lines) {
            var it = parse (l);
            if (l.strip () == "") {result += l; continue;}
            if (all) {
                result += it.indent + it.rest;
            } else if (it.kind == Kind.BULLET || it.kind == Kind.TASK) {
                result += l;
            } else {
                result += it.indent + "- " + it.rest;
            }
        }
        return result;
    }

    /**
     * Numbers on or off for a block of lines, counting from 1
     */
    public string[] toggle_numbers (string[] lines) {
        var all = true;
        foreach (var l in lines) {
            if (l.strip () != "" && parse (l).kind != Kind.NUMBER) {all = false;}
        }
        string[] result = {};
        var n = 1;
        foreach (var l in lines) {
            var it = parse (l);
            if (l.strip () == "") {result += l; continue;}
            if (all) {
                result += it.indent + it.rest;
            } else {
                result += "%s%d. %s".printf (it.indent, n++, it.rest);
            }
        }
        return result;
    }

    /**
     * "Clear done": the text without its ticked checkboxes (and anything indented under
     * them). Returns the text unchanged if there are none.
     */
    public string clear_done (string text) {
        var lines = text.split ("\n");
        var kept = new StringBuilder ();
        var skipping_under = -1;   // indent of a removed item whose children go too
        var first = true;
        foreach (var l in lines) {
            var it = parse (l);
            if (skipping_under >= 0) {
                var lead = 0;
                while (lead < l.length && l[lead] == ' ') {lead++;}
                if (l.strip () != "" && lead > skipping_under) {continue;}
                skipping_under = -1;
            }
            if (it.kind == Kind.TASK && it.done) {
                skipping_under = it.indent.length;
                continue;
            }
            if (!first) {kept.append_c ('\n');}
            kept.append (l);
            first = false;
        }
        return kept.str;
    }

    /**
     * Ctrl+Shift+Up/Down: moves lines first..last past the block above or below. A list
     * item takes the lines indented under it along, and a neighbouring list item is
     * jumped over whole, with its own sub-items. Returns the new text of lines lo..hi, or
     * null when there is nowhere to go. block_start is the line the moved lines begin at
     * afterwards; first itself never changes, last may grow to take sub-items along.
     */
    public string[]? move_lines (string[] lines, int first, int last, bool up,
                                 out int lo, out int hi, out int block_start, out int block_end) {
        lo = hi = block_start = block_end = 0;
        var n = lines.length;
        if (first < 0 || last >= n || first > last) {return null;}
        var lead = lead_of (lines[first]);
        if (parse (lines[first]).kind != Kind.NONE) {
            while (last + 1 < n && is_under (lines[last + 1], lead)) {last++;}
        }

        int a, b;   // the neighbouring block
        if (up) {
            if (first == 0) {return null;}
            b = first - 1;
            a = b;
            while (a > 0 && is_under (lines[a], lead)) {a--;}
        } else {
            if (last + 1 >= n) {return null;}
            a = last + 1;
            b = a;
            if (parse (lines[a]).kind != Kind.NONE) {
                var lead_a = lead_of (lines[a]);
                while (b + 1 < n && is_under (lines[b + 1], lead_a)) {b++;}
            }
        }

        string[] result = {};
        if (up) {
            for (var i = first; i <= last; i++) {result += lines[i];}
            for (var i = a; i <= b; i++) {result += lines[i];}
            lo = a;
            hi = last;
            block_start = a;
        } else {
            for (var i = a; i <= b; i++) {result += lines[i];}
            for (var i = first; i <= last; i++) {result += lines[i];}
            lo = first;
            hi = b;
            block_start = first + (b - a + 1);
        }
        block_end = block_start + (last - first);

        // In a numbered list the item that ends up on top takes the list's first number,
        // so renumbering afterwards counts from where the list started
        var was = parse (lines[lo]);
        var now = parse (result[0]);
        if (was.kind == Kind.NUMBER && now.kind == Kind.NUMBER && was.indent == now.indent && was.number != now.number) {
            result[0] = now.indent + was.number.to_string () + result[0].substring (now.indent.length + now.number.to_string ().length);
        }
        return result;
    }

    private int lead_of (string line) {
        var n = 0;
        while (n < line.length && (line[n] == ' ' || line[n] == '\t')) {n++;}
        return n;
    }

    private bool is_under (string line, int lead) {
        return line.strip () != "" && lead_of (line) > lead;
    }

    /**
     * Bold, italic, strikethrough and code (Ctrl+B, I, Shift+X, E) on a line.
     * start and end are the selection in the line; with no selection, the word at the
     * cursor is used, and outside a word an empty pair is inserted with the cursor inside.
     * Pressing again removes the marks. Returns the new line and the new selection.
     */
    public string toggle_wrap (string line, string mark, int start, int end,
                               out int new_start, out int new_end) {
        var chars = line.char_count ();
        var m = mark.char_count ();
        var c = mark.get_char (0);

        if (start > end) {var t = start; start = end; end = t;}
        if (start == end) {
            // The word around the cursor
            var ws = start;
            var we = end;
            while (ws > 0 && is_word (char_at (line, ws - 1))) {ws--;}
            while (we < chars && is_word (char_at (line, we))) {we++;}
            if (ws == we) {
                new_start = new_end = start + m;
                return splice (line, start, start, mark + mark);
            }
            start = ws;
            end = we;
        }

        // Already marked just outside the selection: remove those marks
        var before = run (line, start, -1, c);
        var after = run (line, end, 1, c);
        if (marked (before, m, mark) && marked (after, m, mark)) {
            var removed = splice (line, end, end + m, "");
            removed = splice (removed, start - m, start, "");
            new_start = start - m;
            new_end = end - m;
            return removed;
        }

        // The selection includes the marks: remove them
        var selected = sub (line, start, end);
        if (selected.char_count () >= 2 * m && selected.has_prefix (mark) && selected.has_suffix (mark)) {
            var inner = sub (selected, m, selected.char_count () - m);
            new_start = start;
            new_end = end - 2 * m;
            return splice (line, start, end, inner);
        }

        new_start = start + m;
        new_end = end + m;
        return splice (line, start, end, mark + selected + mark);
    }

    private bool marked (int run_length, int m, string mark) {
        // "*" italic sits in a run of 1 or 3 (***both***), "**" bold in 2 or 3
        if (mark == "*") {return run_length == 1 || run_length == 3;}
        if (mark == "**") {return run_length == 2 || run_length == 3;}
        return run_length == m;
    }

    private int run (string line, int at, int dir, unichar c) {
        var n = 0;
        var i = dir < 0 ? at - 1 : at;
        var chars = line.char_count ();
        while (i >= 0 && i < chars && char_at (line, i) == c) {n++; i += dir;}
        return n;
    }

    private bool is_word (unichar c) {
        return c.isalnum () || c == '_' || c == '\'' || c == '-';
    }

    public unichar char_at (string s, int index) {
        return s.get_char (s.index_of_nth_char (index));
    }

    public string sub (string s, int start, int end) {
        var b = s.index_of_nth_char (start);
        var e = s.index_of_nth_char (end);
        return s.substring (b, e - b);
    }

    private string splice (string s, int start, int end, string text) {
        return sub (s, 0, start) + text + s.substring (s.index_of_nth_char (end));
    }

    /**
     * Ctrl+K: a link. With text selected: "[text](url)" using a URL from the clipboard if
     * there is one; a selected URL becomes "[](url)". Returns the new text for the
     * selection and where the cursor goes, relative to its start.
     */
    public string make_link (string selected, string? clipboard, out int cursor) {
        if (looks_like_url (selected)) {
            cursor = 1;
            return "[](%s)".printf (selected);
        }
        if (clipboard != null && looks_like_url (clipboard.strip ())) {
            var link = "[%s](%s)".printf (selected, clipboard.strip ());
            cursor = selected == "" ? 1 : link.char_count ();
            return link;
        }
        cursor = selected == "" ? 1 : selected.char_count () + 3;
        return "[%s]()".printf (selected);
    }

    public bool looks_like_url (string s) {
        return !s.contains (" ") && !s.contains ("\n")
            && (s.has_prefix ("http://") || s.has_prefix ("https://") || s.has_prefix ("mailto:")
                || s.has_prefix ("www."));
    }

    /* ---------------------------------------------------------------------- */
    /* Styling: where things are, for the text view to colour                  */
    /* ---------------------------------------------------------------------- */

    public enum Style {
        MARK,        // Markdown characters: dimmed
        BOLD,
        ITALIC,
        STRIKE,
        CODE,        // inline code
        CODE_BLOCK,  // whole lines inside ``` fences
        H1,
        H2,
        H3,
        QUOTE,
        RULE,        // --- : a faint line
        DONE,        // the text of a ticked checkbox
        BOX,         // the "[ ]" of a checkbox: drawn as a box
        LINK,        // the text of [text](url)
        HANG         // a list line: wrapped lines line up under the text (n = prefix chars)
    }

    public struct Span {
        public Style style;
        public int start;
        public int end;
        public int n;        // HANG: characters in the prefix; BOX: 1 if ticked
    }

    private static Regex? re_code = null;
    private static Regex? re_bold = null;
    private static Regex? re_italic = null;
    private static Regex? re_strike = null;
    private static Regex? re_link = null;
    private static Regex? re_heading = null;
    private static Regex? re_fence = null;

    private void init_inline () {
        if (re_code != null) {return;}
        try {
            re_code = new Regex ("(`+)(.+?)\\1");
            re_bold = new Regex ("(\\*\\*|__)(?=\\S)(.+?)(?<=\\S)\\1");
            re_italic = new Regex ("(?<![*\\w])([*_])(?=[^\\s*_])(.+?)(?<=[^\\s*_])\\1(?![*\\w])");
            re_strike = new Regex ("~~(?=\\S)(.+?)(?<=\\S)~~");
            re_link = new Regex ("\\[([^\\]]+)\\]\\(([^)\\s]+)\\)");
            re_heading = new Regex ("^(#{1,6})( +|$)");
            re_fence = new Regex ("^ {0,3}(```|~~~)");
        } catch (RegexError e) {
            critical ("Markdown regex: %s", e.message);
        }
    }

    /**
     * Everything to style in a text. Spans use character offsets into the whole text.
     */
    private class Spans {
        private Span[] items = {};
        public void add (Span s) {items += s;}
        public Span[] all () {return items;}
    }

    public Span[] scan (string text) {
        init ();
        init_inline ();
        var spans = new Spans ();
        var lines = text.split ("\n");
        var offset = 0;
        var in_fence = false;

        foreach (var line in lines) {
            var len = line.char_count ();

            if (re_fence.match (line)) {
                spans.add (Span () {style = Style.CODE_BLOCK, start = offset, end = offset + len});
                spans.add (Span () {style = Style.MARK, start = offset, end = offset + len});
                in_fence = !in_fence;
            } else if (in_fence) {
                spans.add (Span () {style = Style.CODE_BLOCK, start = offset, end = offset + len});
            } else if (is_rule (line)) {
                spans.add (Span () {style = Style.RULE, start = offset, end = offset + len});
            } else {
                var text_start = 0;
                MatchInfo m;
                if (re_heading.match (line, 0, out m)) {
                    var marker = m.fetch (0).char_count ();
                    var level = m.fetch (1).length;
                    var style = level == 1 ? Style.H1 : (level == 2 ? Style.H2 : Style.H3);
                    spans.add (Span () {style = Style.MARK, start = offset, end = offset + marker});
                    spans.add (Span () {style = style, start = offset + marker, end = offset + len});
                    text_start = marker;
                } else {
                    var item = parse (line);
                    var p = item.prefix_length ();
                    var ind = item.indent.char_count ();
                    switch (item.kind) {
                        case Kind.TASK:
                            spans.add (Span () {style = Style.MARK, start = offset + ind, end = offset + ind + 1});
                            spans.add (Span () {style = Style.BOX, start = offset + ind + 2, end = offset + ind + 5, n = item.done ? 1 : 0});
                            if (item.done) {
                                spans.add (Span () {style = Style.DONE, start = offset + p, end = offset + len});
                            }
                            spans.add (Span () {style = Style.HANG, start = offset, end = offset + len, n = p});
                            break;
                        case Kind.BULLET:
                            spans.add (Span () {style = Style.MARK, start = offset + ind, end = offset + ind + 1});
                            spans.add (Span () {style = Style.HANG, start = offset, end = offset + len, n = p});
                            break;
                        case Kind.NUMBER:
                            spans.add (Span () {style = Style.HANG, start = offset, end = offset + len, n = p});
                            break;
                        case Kind.QUOTE:
                            spans.add (Span () {style = Style.MARK, start = offset + ind, end = offset + p});
                            spans.add (Span () {style = Style.QUOTE, start = offset + p, end = offset + len});
                            spans.add (Span () {style = Style.HANG, start = offset, end = offset + len, n = p});
                            break;
                        default:
                            break;
                    }
                    text_start = p;
                }
                scan_inline (line, offset, text_start, spans);
            }
            offset += len + 1;
        }
        return spans.all ();
    }

    private void scan_inline (string line, int offset, int from_char, Spans spans) {
        // Code spans first: nothing else is styled inside them
        var code = new Spans ();
        var from = line.index_of_nth_char (from_char);
        add_matches (re_code, line, from, offset, Style.CODE, 1, null, code);
        foreach (var s in code.all ()) {spans.add (s);}
        add_matches (re_bold, line, from, offset, Style.BOLD, 1, code.all (), spans);
        add_matches (re_italic, line, from, offset, Style.ITALIC, 1, code.all (), spans);
        add_matches (re_strike, line, from, offset, Style.STRIKE, 0, code.all (), spans);
        add_matches (re_link, line, from, offset, Style.LINK, -1, code.all (), spans);
    }

    /**
     * Adds a span for each match: the marks around group `inner` dimmed, the inside styled.
     * mark_group 1: the marks are group 1 at both ends. 0: fixed two-character marks.
     * -1: a link, "[" text "](url)".
     */
    private void add_matches (Regex re, string line, int from, int offset, Style style,
                              int mark_group, Span[]? avoid, Spans spans) {
        MatchInfo m;
        try {
            re.match_full (line, -1, from, 0, out m);
            while (m.matches ()) {
                int s, e, is, ie;
                m.fetch_pos (0, out s, out e);
                m.fetch_pos (mark_group == -1 ? 1 : (mark_group == 1 ? 2 : 1), out is, out ie);
                var cs = offset + line.char_count (s);
                var ce = offset + line.char_count (e);
                var cis = offset + line.char_count (is);
                var cie = offset + line.char_count (ie);
                var clash = false;
                if (avoid != null) {
                    foreach (var a in avoid) {
                        if (cs < a.end && ce > a.start) {clash = true; break;}
                    }
                }
                if (!clash) {
                    spans.add (Span () {style = Style.MARK, start = cs, end = cis});
                    spans.add (Span () {style = style, start = cis, end = cie});
                    spans.add (Span () {style = Style.MARK, start = cie, end = ce});
                }
                m.next ();
            }
        } catch (RegexError e) {
            warning ("Markdown scan: %s", e.message);
        }
    }
}
