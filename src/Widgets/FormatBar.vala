/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: the fold-out row of formatting buttons, below the bottom bar. Hidden until
 * the chevron on the bottom bar opens it; whether it is open is remembered. Each tooltip
 * shows the shortcut, so the bar also teaches the keys.
 */
public class Jorts.FormatBar : Adw.Bin {

    const int ICON_SIZE = 28;   // eleven buttons fit a narrow note

    public Gtk.Revealer revealer;

    construct {
        var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0) {
            halign = Gtk.Align.CENTER,
            margin_bottom = 4
        };
        row.add_css_class ("formatbar");

        row.append (button ("format-text-bold-symbolic", TextView.ACTION_BOLD, TextView.ACCELS_BOLD, _("Bold")));
        row.append (button ("format-text-italic-symbolic", TextView.ACTION_ITALIC, TextView.ACCELS_ITALIC, _("Italic")));
        row.append (button ("format-text-strikethrough-symbolic", TextView.ACTION_STRIKE, TextView.ACCELS_STRIKE, _("Strikethrough")));
        row.append (button ("fastis-heading-symbolic", TextView.ACTION_HEADING, {"<Control>1", "<Control>2", "<Control>3"}, _("Heading: large, medium, small, normal")));
        row.append (button ("checkbox-checked-symbolic", TextView.ACTION_TASK, TextView.ACCELS_TASK, _("Checkbox, or tick it")));
        row.append (button ("view-list-ordered-symbolic", TextView.ACTION_NUMBERS, TextView.ACCELS_NUMBERS, _("Numbered list")));
        row.append (button ("insert-link-symbolic", TextView.ACTION_LINK, TextView.ACCELS_LINK, _("Link")));
        row.append (button ("insert-image-symbolic", TextView.ACTION_IMAGE, null, _("Add a picture (or paste one, or drop it on the note)")));
        // Characters that are hard to type
        var chars = new Gtk.MenuButton () {
            child = new Gtk.Label ("Ω"),     // a label child: no menu arrow beside it
            popover = new CharacterPopover (),
            direction = Gtk.ArrowType.UP,
            width_request = ICON_SIZE,
            height_request = ICON_SIZE,
            has_frame = false,
            focus_on_click = false,
            tooltip_text = _("Characters: arrows, maths, Greek, marks, quotes, currencies, superscript and subscript")
        };
        chars.add_css_class (STYLE_THEMEDBUTTON);
        chars.add_css_class ("charbutton");
        row.append (chars);
        row.append (button ("edit-clear-all-symbolic", TextView.ACTION_CLEAR_DONE, null, _("Clear done: remove ticked checkboxes (Ctrl+Z brings them back)")));
        row.append (button ("x-office-calendar-symbolic", TextView.ACTION_DATE, TextView.ACCELS_DATE, _("Insert today's date")));

        revealer = new Gtk.Revealer () {
            child = row,
            transition_type = Gtk.RevealerTransitionType.SLIDE_UP
        };
        Application.settings.bind (KEY_FORMATBAR, revealer, "reveal-child", SettingsBindFlags.GET);
        child = revealer;
    }

    private Gtk.Button button (string icon, string action, string[]? accels, string description) {
        var b = new Gtk.Button () {
            action_name = TextView.ACTION_PREFIX + action,
            icon_name = icon,
            width_request = ICON_SIZE,
            height_request = ICON_SIZE,
            has_frame = false,
            focus_on_click = false,
            tooltip_markup = Jorts.markup_accel_tooltip (accels, description)
        };
        b.add_css_class (STYLE_THEMEDBUTTON);
        return b;
    }
}
