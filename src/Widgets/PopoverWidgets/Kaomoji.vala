/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: kaomoji as one more section of GTK's emoji picker, after Flags, with its
 * own button in the picker's bottom row. GTK offers no way to add a section, so this
 * finds the picker's list and bottom row inside it (as built by GTK 4.22). If a later
 * GTK is built differently, the section is simply not added.
 */
namespace Jorts.Kaomoji {

    const string[] FACES = {
        "¯\\_(ツ)_/¯", "☜(⌒▽⌒)☞", "(｡◕‿◕｡)", "ʕ•ᴥ•ʔ", "(•‿•)", "ಠ_ಠ",
        "(╯°□°)╯︵┻━┻", "┬─┬ノ(º_ºノ)", "(ノ◕ヮ◕)ノ*:･ﾟ✧", "(^_^)", "(^o^)/", "(>_<)",
        "(T_T)", "(¬‿¬)", "(⊙_⊙)", "♪(´▽｀)", "(っ˘ω˘ς)", "✌(◕‿-)✌",
        "(づ｡◕‿‿◕｡)づ", "(ﾉ´ヮ`)ﾉ*: ･ﾟ", "(•_•)", "( ˘▽˘)っ♨", "(￣ー￣)ｂ", "m(_ _)m"
    };

    public void extend (Gtk.EmojiChooser chooser) {
        var search = find<Gtk.SearchEntry> (chooser);
        var scrolled = find<Gtk.ScrolledWindow> (chooser);
        Gtk.FlowBox? toolbar = null;
        find_flowbox_with_class (chooser, "emoji-toolbar", ref toolbar);
        Gtk.Box? list = null;
        if (scrolled != null) {
            var inner = scrolled.child;
            if (inner is Gtk.Viewport) {inner = ((Gtk.Viewport) inner).child;}
            list = inner as Gtk.Box;
        }
        if (search == null || scrolled == null || toolbar == null || list == null) {
            debug ("The emoji picker is built differently: no kaomoji section");
            return;
        }

        var heading = new Gtk.Label (_("Kaomoji")) {xalign = 0};
        var faces = new Gtk.FlowBox () {
            selection_mode = Gtk.SelectionMode.NONE,
            min_children_per_line = 2,
            max_children_per_line = 3,
            homogeneous = true
        };
        foreach (var face in FACES) {
            var b = new Gtk.Button.with_label (face) {has_frame = false};
            b.add_css_class ("kaomoji");
            b.clicked.connect (() => {
                chooser.activate_action (TextView.ACTION_PREFIX + TextView.ACTION_INSERT, "s", face);
                chooser.popdown ();
            });
            faces.append (b);
        }
        list.append (heading);
        list.append (faces);

        // Its button in the bottom row scrolls to it, like the others
        var button = new Gtk.Button.with_label ("ツ") {
            has_frame = false,
            tooltip_text = _("Kaomoji")
        };
        button.add_css_class ("emoji-section");
        button.clicked.connect (() => {
            Graphene.Point at;
            if (heading.compute_point (list, Graphene.Point () {x = 0, y = 0}, out at)) {
                scrolled.vadjustment.value = at.y;
            }
        });
        toolbar.max_children_per_line = uint.max (toolbar.max_children_per_line, 11);
        toolbar.append (button);

        // The picker's search knows only emoji: kaomoji step aside while searching
        search.search_changed.connect (() => {
            var searching = search.text != "";
            heading.visible = !searching;
            faces.visible = !searching;
        });
    }

    private T? find<T> (Gtk.Widget root) {
        for (var w = root.get_first_child (); w != null; w = w.get_next_sibling ()) {
            if (w is T) {return (T) w;}
            var deeper = find<T> (w);
            if (deeper != null) {return deeper;}
        }
        return null;
    }

    private void find_flowbox_with_class (Gtk.Widget root, string css, ref Gtk.FlowBox? found) {
        for (var w = root.get_first_child (); w != null && found == null; w = w.get_next_sibling ()) {
            if (w is Gtk.FlowBox && w.has_css_class (css)) {
                found = (Gtk.FlowBox) w;
                return;
            }
            find_flowbox_with_class (w, css, ref found);
        }
    }
}
