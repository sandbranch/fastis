/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: the note's group, folded out in its menu by the folder button. Type a name
 * (Enter puts the note in it, making the group if it is new) or pick one of the groups
 * there are. The tray menu shows each group as a submenu; on Nextcloud a group is a
 * subcategory of the stickies' category, so it travels with the note.
 */
public class Jorts.GroupBox : Gtk.Box {

    private Gtk.Entry entry;
    private Gtk.Box choices;

    construct {
        orientation = Gtk.Orientation.VERTICAL;
        spacing = 2;
        margin_top = 4;
        margin_bottom = 4;

        var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 4);
        entry = new Gtk.Entry () {
            hexpand = true,
            placeholder_text = _("New group"),
            tooltip_text = _("Type a group name and press Enter")
        };
        entry.activate.connect (() => apply (entry.text));
        var set_button = new Gtk.Button.with_label (_("Put in group")) {
            tooltip_text = _("Put this note in the group named here")
        };
        set_button.add_css_class ("suggested-action");
        set_button.clicked.connect (() => apply (entry.text));
        row.append (entry);
        row.append (set_button);
        append (row);

        choices = new Gtk.Box (Gtk.Orientation.VERTICAL, 2);
        append (choices);

        map.connect (refresh);
    }

    /**
     * Put the cursor in the name field, to type a group at once
     */
    public void focus_name () {
        entry.grab_focus ();
    }

    private unowned StickyNoteWindow? note () {
        return get_root () as StickyNoteWindow;
    }

    /**
     * The groups there are, the note's own ticked, and No group
     */
    private void refresh () {
        var window = note ();
        if (window == null) {return;}
        entry.text = "";
        Gtk.Widget? child;
        while ((child = choices.get_first_child ()) != null) {choices.remove (child);}

        var groups = Application.note_manager.groups ();
        foreach (var group in groups) {
            choices.append (choice (group, group, window.note_group == group));
        }
        choices.append (choice (_("No group"), "", window.note_group == ""));

        // A note shared read-only cannot be moved on the server
        sensitive = !window.nc_readonly;
    }

    private Gtk.Button choice (string label, string group, bool current) {
        var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 6);
        var tick = new Gtk.Image.from_icon_name ("object-select-symbolic") {opacity = current ? 1 : 0};
        var text = new Gtk.Label (label) {xalign = 0, hexpand = true, ellipsize = Pango.EllipsizeMode.END};
        box.append (tick);
        box.append (text);
        var b = new Gtk.Button () {has_frame = false, child = box};
        b.clicked.connect (() => apply (group));
        return b;
    }

    private void apply (string group) {
        var window = note ();
        if (window == null) {return;}
        Application.note_manager.set_group (window, group);
        refresh ();
    }
}
