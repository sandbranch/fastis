/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: start at login with a plain XDG autostart entry
 * (~/.config/autostart/APP_ID.desktop), which works for a .deb install.
 * Upstream asked the Flatpak background portal instead.
 */
public class Jorts.Autostart {

    private static string entry_path () {
        return Path.build_filename (Environment.get_user_config_dir (), "autostart", APP_ID + ".desktop");
    }

    public static bool is_set () {
        return FileUtils.test (entry_path (), FileTest.EXISTS);
    }

    public void set_enabled (bool enabled) {
        var path = entry_path ();
        try {
            if (!enabled) {
                if (FileUtils.test (path, FileTest.EXISTS)) {
                    FileUtils.unlink (path);
                }
                return;
            }
            DirUtils.create_with_parents (Path.get_dirname (path), 0755);
            FileUtils.set_contents (path, string.join ("\n",
                "[Desktop Entry]",
                "Type=Application",
                "Name=Jorts",   // NAME: follows the rename
                "Exec=" + APP_ID,
                "Icon=" + APP_ID,
                "X-GNOME-Autostart-enabled=true",
                ""));
        } catch (Error e) {
            warning ("Autostart: %s", e.message);
        }
    }
}
