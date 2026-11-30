/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/*************************************************/
/**
* Responsible to apply RedactedScript font
* Give it a window and it will simply follow settings
*/
public class Jorts.ScribblyController : Object {

    private const string STYLE_SCRIBBLED = "scribbled";
    private unowned Gtk.Widget widget;

    private bool _scribble;
    public bool scribble {
        get { return _scribble;}
        set { scribbly_set (value);}
    }

    public ScribblyController (Gtk.Widget widget) {
        this.widget = widget;

        Jorts.Settings.get_default ().bind (KEY_SCRIBBLY,
            this, "scribble",
            SettingsBindFlags.DEFAULT);
    }

    /**
    * Wrapper to abstract setting/removing CSS as a bool
    */
    private void scribbly_set (bool if_scribbly) {
        debug ("Scribbly mode changed!");
        if (if_scribbly) {
            widget.add_css_class (STYLE_SCRIBBLED);
            return;
        }

        widget.remove_css_class (STYLE_SCRIBBLED);
    }

    ~ScribblyController () {
        //debug ("Destroyed");
        widget = null;
    }
}
