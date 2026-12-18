/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/**
 * A custom wrapper for GSettings so we set and get like any other object
 */
public class Jorts.Settings : GLib.Settings {

    public bool scribbly_mode_active {get; set;}
    public bool hide_bar {get; set;}
    public bool format_as_you_type {get; set;}   // sandbranch
    public bool formatting_bar {get; set;}       // sandbranch
    public bool spell_check {get; set;}          // sandbranch
    public bool autostart {get; set;}

    private const string[] KEYS_TO_INIT = {
        KEY_SCRIBBLY,
        KEY_HIDEBAR,
        KEY_AUTOFORMAT,
        KEY_FORMATBAR,
        KEY_SPELLCHECK,
        KEY_AUTOSTART
    };

    // Ensure only once instance, accessible whenever needed.
    private static Settings? instance;
    public static Settings get_default () {
        if (instance == null) {
            instance = new Settings ();
        }
        return instance;
    }

    private Settings () {
        Object (schema_id: APP_ID);

        foreach (var key in KEYS_TO_INIT) {
            init (key);
        }
    }

    inline void init (string key) {
        bind (key, this, key, SettingsBindFlags.DEFAULT);
    }
}
