/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: a row of things to do with this note, at the top of its menu: lock it
 * against edits (a padlock button, pressed in while locked),
 * pin it on top and on every workspace, duplicate it, set a reminder, put it in a group
 */
public class Jorts.NoteActionsBox : Jorts.Box {

    /**
     * Folds out the reminder choices (Jorts.ReminderBox) below this row
     */
    public Gtk.ToggleButton remind_button;

    /**
     * Folds out the group choices (Jorts.GroupBox) below this row
     */
    public Gtk.ToggleButton group_button;

    public NoteActionsBox () {
        Object (
            orientation: Gtk.Orientation.HORIZONTAL,
            child_spacing: Spacing.LINKED,
            homogeneous: true,
            hexpand: true
        );
    }

    construct {
        var lock_button = new Gtk.ToggleButton () {
            action_name = StickyNoteWindow.ACTION_PREFIX + StickyNoteWindow.ACTION_LOCK,
            icon_name = "fastis-locked-symbolic"
        };
        lock_button.notify["active"].connect (() => {
            lock_button.tooltip_markup = Jorts.markup_accel_tooltip (
                StickyNoteWindow.ACCELS_LOCK,
                lock_button.active ? _("Locked: click to unlock") : _("Lock this note against changes")
            );
        });
        lock_button.notify_property ("active");
        append (lock_button);

        // Pinning needs the fastis-positions extension; say so when it is not running
        var pin_button = new Gtk.ToggleButton () {
            action_name = StickyNoteWindow.ACTION_PREFIX + StickyNoteWindow.ACTION_PIN,
            icon_name = "view-pin-symbolic",
            tooltip_text = _("Pin: keep on top and on every workspace")
        };
        map.connect (() => {
            Positions.extension_active.begin ((obj, res) => {
                if (Positions.extension_active.end (res)) {
                    pin_button.tooltip_text = _("Pin: keep on top and on every workspace");
                } else {
                    pin_button.tooltip_text = _("Pin: keep on top and on every workspace. Needs the Fästis note positions extension in GNOME Shell, which is not running.");
                }
            });
        });
        append (pin_button);

        append (new Gtk.Button () {
            action_name = StickyNoteWindow.ACTION_PREFIX + StickyNoteWindow.ACTION_DUPLICATE,
            icon_name = "edit-copy-symbolic",
            tooltip_text = _("Duplicate this note")
        });

        remind_button = new Gtk.ToggleButton () {
            icon_name = "alarm-symbolic",
            tooltip_text = _("Remind me")
        };
        append (remind_button);

        group_button = new Gtk.ToggleButton () {
            icon_name = "folder-symbolic",
            tooltip_text = _("Group")
        };
        append (group_button);

        // One fold-out at a time
        remind_button.toggled.connect (() => {if (remind_button.active) {group_button.active = false;}});
        group_button.toggled.connect (() => {if (group_button.active) {remind_button.active = false;}});
    }
}
