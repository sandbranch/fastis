/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/**
* A subclass of Gtk.EditableLabel, incorporating some conveniences
*/
public class Jorts.EditableLabel : Granite.Box {

    private const string STYLE_MONOSPACE = "monospace";
    private Gtk.EditableLabel editablelabel;
    public signal void changed ();

    public string text {
        owned get {return editablelabel.text.dup ();}
        set {editablelabel.text = value;}
    }

    public bool editing {
        get {return editablelabel.editing;}
        set {editablelabel.editing = value;}
    }

    public bool monospace {
        get {return STYLE_MONOSPACE in this.css_classes;}
        set {mono_set (value);}
    }

    public EditableLabel () {
        Object (
            orientation: Gtk.Orientation.HORIZONTAL,
            spacing: Granite.Box.Spacing.DOUBLE,
            tooltip_markup: Granite.markup_accel_tooltip (
                {"<Control>L"},
                //TRANSLATORS: Tooltip when a user hovers the title of a sticky note. You are not constrained by space
                _("Click to edit the title")
            )
        );
    }

    construct {
        var motion_controller = new Gtk.EventControllerMotion ();
        add_controller (motion_controller);

        editablelabel = new Gtk.EditableLabel ("") {
            xalign = 0.5f,
            halign = Gtk.Align.CENTER,
            valign = Gtk.Align.CENTER,
        };

        var dummy_button = new Gtk.Button.from_icon_name ("edit-symbolic") {opacity = 0};
        var button = new Gtk.Button.from_icon_name ("edit-symbolic");
        button.add_css_class (STYLE_THEMEDBUTTON);

        var revealer = new Gtk.Revealer () {
            child = button,
            transition_type = Gtk.RevealerTransitionType.CROSSFADE
        };

                // Dummy button so the label is perfectly centered
        append (dummy_button);
        append (editablelabel);
        append (revealer);

        // TODO: This is really evil
        var stack = editablelabel.get_last_child ();
        var label = (Gtk.Label)stack.get_first_child ();
        label.ellipsize = Pango.EllipsizeMode.MIDDLE;

        motion_controller.bind_property (
            "contains-pointer",
            revealer, "reveal-child",
            GLib.BindingFlags.DEFAULT
        );

        motion_controller.enter.connect (on_enter);
        motion_controller.leave.connect (on_leave);

        editablelabel.changed.connect (repeat_change);
        dummy_button.clicked.connect (on_click);
        button.clicked.connect (on_click);
    }

    /**
    * Not using a lambda as they tend to memory leak
    */
    private void repeat_change () {changed ();}

    private void mono_set (bool if_mono) {
        if (if_mono) {
            this.add_css_class (STYLE_MONOSPACE);
            return;
        }
        remove_css_class (STYLE_MONOSPACE);
    }

    private void on_click () {
        editablelabel.editing = !editablelabel.editing;
    }

    private void on_enter () {
        set_cursor_from_name ("text");
    }

    private void on_leave () {
        set_cursor_from_name ("default");
    }

    ~EditableLabel () {
        //debug ("Destroyed");
    }
}
