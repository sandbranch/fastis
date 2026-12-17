/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: plain GTK stand-ins for the few Granite pieces Jorts used, so Jorts runs on
 * libadwaita and follows the desktop's own style instead of forcing elementary's.
 */
namespace Jorts {

    // Jorts.TOOLTIP_SECONDARY_TEXT_MARKUP
    public const string TOOLTIP_SECONDARY_TEXT_MARKUP = "<span weight=\"600\" size=\"smaller\" alpha=\"75%\">%s</span>";

    /**
     * Like Jorts.markup_accel_tooltip: a description, and below it the shortcuts, dimmed
     */
    public string markup_accel_tooltip (string[]? accels, string? description = null) {
        string[] parts = {};
        if (description != null && description != "") {
            parts += Markup.escape_text (description);
        }
        if (accels != null && accels.length > 0) {
            string[] labels = {};
            foreach (unowned var accel in accels) {
                uint key; Gdk.ModifierType mods;
                if (Gtk.accelerator_parse (accel, out key, out mods)) {
                    labels += Gtk.accelerator_get_label (key, mods);
                }
            }
            if (labels.length > 0) {
                parts += TOOLTIP_SECONDARY_TEXT_MARKUP.printf (Markup.escape_text (string.joinv (", ", labels)));
            }
        }
        return string.joinv ("\n", parts);
    }

    /**
     * Like Jorts.Box: a Gtk.Box with spacing from a small fixed scale
     */
    public class Box : Gtk.Box {
        public enum Spacing {
            NONE,
            HALF,
            SINGLE,
            DOUBLE,
            LINKED;

            public int pixels () {
                switch (this) {
                    case HALF: return 3;
                    case SINGLE: return 6;
                    case DOUBLE: return 12;
                    default: return 0;
                }
            }
        }

        private Spacing _child_spacing = Spacing.SINGLE;
        public Spacing child_spacing {
            get {return _child_spacing;}
            set construct {
                _child_spacing = value;
                spacing = value.pixels ();
                if (value == LINKED) {add_css_class ("linked");} else {remove_css_class ("linked");}
            }
        }

        public Box (Gtk.Orientation orientation, Spacing child_spacing = Spacing.SINGLE) {
            Object (orientation: orientation, child_spacing: child_spacing);
        }
    }

    /**
     * Like Jorts.HeaderLabel: a bold label with an optional dimmed line under it
     */
    public class HeaderLabel : Gtk.Box {
        private Gtk.Label title;
        private Gtk.Label secondary;

        public string label {
            get {return title.label;}
            set {title.label = value;}
        }

        public Gtk.Widget? mnemonic_widget {
            get {return title.mnemonic_widget;}
            set {title.mnemonic_widget = value;}
        }

        public Pango.EllipsizeMode ellipsize {
            get {return title.ellipsize;}
            set {title.ellipsize = value; secondary.ellipsize = value;}
        }

        public string? secondary_text {
            get {return secondary.label;}
            set {
                secondary.label = value ?? "";
                secondary.visible = value != null && value != "";
            }
        }

        construct {
            orientation = Gtk.Orientation.VERTICAL;
            title = new Gtk.Label ("") {xalign = 0, use_underline = true};
            title.add_css_class ("heading");
            secondary = new Gtk.Label ("") {xalign = 0, wrap = true, visible = false};
            secondary.add_css_class ("dim-label");
            secondary.add_css_class ("caption");
            append (title);
            append (secondary);
        }

        public HeaderLabel (string label) {
            this.label = label;
        }
    }
}
