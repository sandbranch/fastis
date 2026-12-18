/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 *
 * The Markdown rules of src/Utils/Markdown.vala
 */

void eq (string? got, string? want) {
    assert_cmpstr (got, CompareOperator.EQ, want);
}

void test_parse () {
    var i = Jorts.Md.parse ("  - [x] milk");
    assert (i.kind == Jorts.Md.Kind.TASK && i.done && i.indent == "  " && i.rest == "milk");
    i = Jorts.Md.parse ("- bread");
    assert (i.kind == Jorts.Md.Kind.BULLET && i.marker == "- " && i.rest == "bread");
    i = Jorts.Md.parse ("12. eggs");
    assert (i.kind == Jorts.Md.Kind.NUMBER && i.number == 12 && i.rest == "eggs");
    i = Jorts.Md.parse ("> said");
    assert (i.kind == Jorts.Md.Kind.QUOTE && i.rest == "said");
    assert (Jorts.Md.parse ("- - -").kind == Jorts.Md.Kind.NONE);
    assert (Jorts.Md.parse ("***").kind == Jorts.Md.Kind.NONE);
    assert (Jorts.Md.parse ("*emphasis*").kind == Jorts.Md.Kind.NONE);
    assert (Jorts.Md.parse ("2026 was").kind == Jorts.Md.Kind.NONE);
}

void test_autoformat () {
    eq (Jorts.Md.autoformat ("* "), "- ");
    eq (Jorts.Md.autoformat ("  + "), "  - ");
    eq (Jorts.Md.autoformat ("[] "), "- [ ] ");
    eq (Jorts.Md.autoformat ("[ ] "), "- [ ] ");
    eq (Jorts.Md.autoformat ("- [] "), "- [ ] ");
    eq (Jorts.Md.autoformat ("- "), null);
    eq (Jorts.Md.autoformat ("1. "), null);
    eq (Jorts.Md.autoformat ("hello "), null);
    eq (Jorts.Md.autoformat ("*bold "), null);
}

void test_next_marker () {
    eq (Jorts.Md.next_marker (Jorts.Md.parse ("- [x] a")), "- [ ] ");
    eq (Jorts.Md.next_marker (Jorts.Md.parse ("* a")), "- ");
    eq (Jorts.Md.next_marker (Jorts.Md.parse ("9. a")), "10. ");
    eq (Jorts.Md.next_marker (Jorts.Md.parse ("3) a")), "4) ");
    eq (Jorts.Md.next_marker (Jorts.Md.parse ("> a")), "> ");
}

string apply (string text, Jorts.Md.Edit[] edits) {
    // edits are in order and do not overlap: apply from the end
    var result = text;
    for (var i = edits.length - 1; i >= 0; i--) {
        var e = edits[i];
        result = Jorts.Md.sub (result, 0, e.start) + e.text + result.substring (result.index_of_nth_char (e.end));
    }
    return result;
}

void test_renumber () {
    var text = "Todo\n1. a\n1. b\n   - sub\n5. c\n\nafter";
    var edits = Jorts.Md.renumber (text.split ("\n"), 2);
    eq (apply (text, edits), "Todo\n1. a\n2. b\n   - sub\n3. c\n\nafter");
    text = "3. x\n9. y";
    eq (apply (text, Jorts.Md.renumber (text.split ("\n"), 1)), "3. x\n4. y");
    text = "1. å\n1. ö";
    eq (apply (text, Jorts.Md.renumber (text.split ("\n"), 0)), "1. å\n2. ö");
}

void test_heading () {
    eq (Jorts.Md.toggle_heading ("Shopping", 1), "# Shopping");
    eq (Jorts.Md.toggle_heading ("# Shopping", 1), "Shopping");
    eq (Jorts.Md.toggle_heading ("# Shopping", 2), "## Shopping");
    eq (Jorts.Md.toggle_heading ("#hashtag", 1), "# #hashtag");
}

void test_task () {
    eq (Jorts.Md.toggle_task ("milk"), "- [ ] milk");
    eq (Jorts.Md.toggle_task ("  - milk"), "  - [ ] milk");
    eq (Jorts.Md.toggle_task ("- [ ] milk"), "- [x] milk");
    eq (Jorts.Md.toggle_task ("- [x] milk"), "- [ ] milk");
    eq (Jorts.Md.toggle_task ("2. milk"), "- [ ] milk");
}

void test_lists () {
    eq (string.joinv ("\n", Jorts.Md.toggle_bullets ({"a", "", "b"})), "- a\n\n- b");
    eq (string.joinv ("\n", Jorts.Md.toggle_bullets ({"- a", "- [ ] b"})), "a\nb");
    eq (string.joinv ("\n", Jorts.Md.toggle_bullets ({"- a", "b"})), "- a\n- b");
    eq (string.joinv ("\n", Jorts.Md.toggle_numbers ({"a", "- b"})), "1. a\n2. b");
    eq (string.joinv ("\n", Jorts.Md.toggle_numbers ({"1. a", "2. b"})), "a\nb");
}

void test_clear_done () {
    eq (Jorts.Md.clear_done ("Shop\n- [x] milk\n  note on milk\n- [ ] bread\n- [X] eggs\nend"),
        "Shop\n- [ ] bread\nend");
    eq (Jorts.Md.clear_done ("nothing"), "nothing");
}

void test_wrap () {
    int s, e;
    eq (Jorts.Md.toggle_wrap ("buy milk now", "**", 4, 8, out s, out e), "buy **milk** now");
    assert (s == 6 && e == 10);
    eq (Jorts.Md.toggle_wrap ("buy **milk** now", "**", 6, 10, out s, out e), "buy milk now");
    assert (s == 4 && e == 8);
    // no selection: the word at the cursor
    eq (Jorts.Md.toggle_wrap ("buy milk now", "*", 6, 6, out s, out e), "buy *milk* now");
    // italic inside bold is not mistaken for italic
    eq (Jorts.Md.toggle_wrap ("buy **milk** now", "*", 6, 10, out s, out e), "buy ***milk*** now");
    eq (Jorts.Md.toggle_wrap ("buy ***milk*** now", "*", 7, 11, out s, out e), "buy **milk** now");
    // selection including the marks
    eq (Jorts.Md.toggle_wrap ("a ~~b~~ c", "~~", 2, 7, out s, out e), "a b c");
    // outside a word: an empty pair, cursor inside
    eq (Jorts.Md.toggle_wrap ("a ", "**", 2, 2, out s, out e), "a ****");
    assert (s == 4 && e == 4);
    // non-ASCII
    eq (Jorts.Md.toggle_wrap ("köp mjölk", "**", 4, 9, out s, out e), "köp **mjölk**");
}

void test_link () {
    int c;
    eq (Jorts.Md.make_link ("Fästis", "https://example.com", out c), "[Fästis](https://example.com)");
    eq (Jorts.Md.make_link ("https://example.com", null, out c), "[](https://example.com)");
    assert (c == 1);
    eq (Jorts.Md.make_link ("text", "not a url", out c), "[text]()");
    assert (c == 7);
}

int count (Jorts.Md.Span[] spans, Jorts.Md.Style style) {
    var n = 0;
    foreach (var s in spans) {if (s.style == style) {n++;}}
    return n;
}

Jorts.Md.Span? first (Jorts.Md.Span[] spans, Jorts.Md.Style style) {
    foreach (var s in spans) {if (s.style == style) {return s;}}
    return null;
}

void test_move () {
    int lo, hi, start, end;
    string[] t = {"- a", "- b", "  - b1", "- c"};
    var r = Jorts.Md.move_lines (t, 3, 3, true, out lo, out hi, out start, out end);
    assert (string.joinv ("|", r) == "- c|- b|  - b1");
    assert (lo == 1 && hi == 3 && start == 1 && end == 1);
    r = Jorts.Md.move_lines (t, 1, 1, false, out lo, out hi, out start, out end);
    assert (string.joinv ("|", r) == "- c|- b|  - b1");
    assert (lo == 1 && hi == 3 && start == 2 && end == 3);
    r = Jorts.Md.move_lines (t, 0, 0, false, out lo, out hi, out start, out end);
    assert (string.joinv ("|", r) == "- b|  - b1|- a");
    assert (start == 2);
    assert (Jorts.Md.move_lines (t, 0, 0, true, out lo, out hi, out start, out end) == null);
    assert (Jorts.Md.move_lines (t, 3, 3, false, out lo, out hi, out start, out end) == null);
    string[] p = {"one", "two", "three"};
    r = Jorts.Md.move_lines (p, 0, 1, false, out lo, out hi, out start, out end);
    assert (string.joinv ("|", r) == "three|one|two");
    assert (start == 1 && end == 2);
    string[] num = {"1. a", "2. b"};
    r = Jorts.Md.move_lines (num, 0, 0, false, out lo, out hi, out start, out end);
    assert (string.joinv ("|", r) == "1. b|1. a");   // renumbering then makes it 2.
    string[] num5 = {"5. a", "6. b"};
    r = Jorts.Md.move_lines (num5, 1, 1, true, out lo, out hi, out start, out end);
    assert (string.joinv ("|", r) == "5. b|5. a");
}

void test_scan () {
    var spans = Jorts.Md.scan ("# Title\n- [x] done **now**\n`*not italic*` and *yes*\n```\n**code**\n```\n---");
    assert (count (spans, Jorts.Md.Style.H1) == 1);
    assert (count (spans, Jorts.Md.Style.DONE) == 1);
    assert (count (spans, Jorts.Md.Style.BOLD) == 1);
    assert (count (spans, Jorts.Md.Style.ITALIC) == 1);     // only *yes*
    assert (count (spans, Jorts.Md.Style.CODE) == 1);
    assert (count (spans, Jorts.Md.Style.CODE_BLOCK) == 3);
    assert (count (spans, Jorts.Md.Style.RULE) == 1);
    var box = first (spans, Jorts.Md.Style.BOX);
    assert (box.start == 10 && box.end == 13 && box.n == 1);  // "[x]" on line 2
    var h1 = first (spans, Jorts.Md.Style.H1);
    assert (h1.start == 2 && h1.end == 7);

    // character offsets, not bytes
    spans = Jorts.Md.scan ("åäö **fet**");
    var b = first (spans, Jorts.Md.Style.BOLD);
    assert (b.start == 6 && b.end == 9);

    // a bullet hangs, the dash is dimmed
    spans = Jorts.Md.scan ("- item");
    assert (first (spans, Jorts.Md.Style.HANG).n == 2);
    var mark = first (spans, Jorts.Md.Style.MARK);
    assert (mark.start == 0 && mark.end == 1);
}

public int main (string[] args) {
    Test.init (ref args);
    Test.add_func ("/md/parse", test_parse);
    Test.add_func ("/md/autoformat", test_autoformat);
    Test.add_func ("/md/next_marker", test_next_marker);
    Test.add_func ("/md/renumber", test_renumber);
    Test.add_func ("/md/heading", test_heading);
    Test.add_func ("/md/task", test_task);
    Test.add_func ("/md/lists", test_lists);
    Test.add_func ("/md/clear_done", test_clear_done);
    Test.add_func ("/md/wrap", test_wrap);
    Test.add_func ("/md/link", test_link);
    Test.add_func ("/md/scan", test_scan);
    Test.add_func ("/md/move", test_move);
    return Test.run ();
}
