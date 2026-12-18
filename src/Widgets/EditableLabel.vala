/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/**
 * A subclass of Gtk.EditableLabel, incorporating some conveniences
 */
public class Jorts.EditableLabel : Adw.Bin {

    private const string STYLE_MONOSPACE = "monospace";
    private Gtk.EditableLabel editablelabel;

    /**
     * Connect to this signal to know whenever text has changed
     */
    public signal void changed ();

    /**
     * The text displayed by the EditableLabel
     */
    public string text {
        owned get {return editablelabel.text.dup ();}
        set {editablelabel.text = value;}
    }

    /**
     * Whether the EditableLabel is currently in text-editing mode
     *
     * Set this to true to start editing
     */
    public bool editing {
        get {return editablelabel.editing;}
        set {
            if (value && locked) {return;}
            editablelabel.editing = value;
        }
    }

    /**
     * sandbranch: a locked note's title cannot be edited
     */
    private bool _locked = false;
    public bool locked {
        get {return _locked;}
        set {
            _locked = value;
            if (value && editablelabel.editing) {editablelabel.stop_editing (true);}
            editablelabel.editable = !value;
        }
    }

    /**
     * Whether the label uses the default monospaced font
     */
    public bool monospace {
        get {return STYLE_MONOSPACE in css_classes;}
        set {
            if (value) {
                add_css_class (STYLE_MONOSPACE);
                return;
            }
            remove_css_class (STYLE_MONOSPACE);
        }
    }

    public EditableLabel () {
        Object (
            margin_start: 20,
            margin_end: 20
        );
    }

    construct {
        editablelabel = new Gtk.EditableLabel ("") {
            xalign = 0.5f,
            halign = Gtk.Align.CENTER,
            valign = Gtk.Align.CENTER,
            tooltip_markup = Jorts.markup_accel_tooltip (
                {"<Control>L"},
                //TRANSLATORS: Tooltip when a user hovers the title of a sticky note. You are not constrained by space
                _("Click to edit the title")
            )
        };
        child = editablelabel;

        editablelabel.changed.connect (repeat_change);

        var gestureclick = new Gtk.GestureClick ();
        add_controller (gestureclick);

        gestureclick.released.connect (on_click);
    }

    /**
     * Not using a lambda as they tend to memory leak
     */
    private void repeat_change () {
        changed ();
    }

    private void on_click () {
        editing = true;
    }

    ~EditableLabel () {
        //debug ("Destroyed");
    }
}
