/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

/**
 * Represents the storage file on-disk, handling proper path and taking care of potential migrations internally  
 * 
 * Used by the {@link Jorts.NoteManager}
 *
 * @param the name of the storage file
 */
public class Jorts.Storage : Object {

    /**
     * We define Storage as if it weren't only for Jorts. It just feels more "proper" to me
     */
    public string filename {get; construct;}

    private File datadir;
    private string storage_file_path;
    private File storage_file;

    // sandbranch: notes from Jorts (the .deb we built before the rename, and the Flatpak).
    // Copied, never moved, and only while Fästis has no notes of its own yet.
    private const string[] LEGACY_DATA = {".local/share/page.codeberg.elly_code.jorts",
                                          ".var/app/page.codeberg.elly_code.jorts/data"};

    public Storage (string filename) {
        Object (filename: filename);
    }

    construct {
        string path_data;
        if (is_sandboxed ()) {
            path_data = Environment.get_user_data_dir ();

        } else {
            path_data = GLib.Path.build_path (Path.DIR_SEPARATOR_S, Environment.get_user_data_dir (), APP_ID);
        }

        datadir = File.new_for_path (path_data);
        ensure_datadir ();

        storage_file_path = GLib.Path.build_path (Path.DIR_SEPARATOR_S, path_data, filename);
        debug ("\nAll your notes are safe at: %s\n", storage_file_path);
        storage_file = File.new_for_path (storage_file_path);

        migrate_old_storage ();
    }

    /**
     * Persistently check for the data directory and create if there is none 
     */
    private void ensure_datadir () {
        debug ("do we have a data directory?");
        if (datadir.query_exists ()) {
            debug ("Yes, nevermind");
            return;
        }

        try {
            datadir.make_directory_with_parents ();
            debug ("yes we do now");

        } catch (Error e) {
            warning ("Failed to prepare target data directory %s", e.message);
        }
    }

    /**
     * Converts a Json.Node into a string and take care of saving it
     */
    public void save (Json.Array json_data) {
        ensure_datadir ();
        debug ("Writing %u elements (Should be same number as sticky notes)", json_data.get_length ());

        try {
            var generator = new Json.Generator ();
            var node = new Json.Node (Json.NodeType.ARRAY);
            node.set_array (json_data);
            generator.set_root (node);
            generator.to_file (storage_file_path);

        } catch (Error e) {
            warning ("Failed to save notes %s", e.message);
        }

        debug ("\n (%u notes saved)", json_data.get_length ());
    }

    /**
     * Grab from storage, into a Json.Node we can parse. Insist if necessary
     */
    public Json.Array load () {
        debug ("Loading from storage letsgo");
        var parser = new Json.Parser ();
        var array = new Json.Array ();

        try {
            parser.load_from_mapped_file (storage_file_path);
            var node = parser.get_root ();
            array = node.get_array ();

        } catch (Error e) {
            warning ("Failed to load from storage %s", e.message);

        }

        debug ("Retrieved %ui elements", array.get_length ());
        return array;
    }

    /**
     * In unsandboxed setups we create our own subfolder to ensure everything is tidy
     *
     * We keep this as a function so we can extend it if needed
     */
    inline bool is_sandboxed () {
        return File.new_for_path ("/.flatpak-info").query_exists ();
    }

    /**
     * pull out of subfolder
     */
    public void migrate_old_storage () {
        if (storage_file.query_exists ()) {
            return;
        }
        foreach (unowned string legacy in LEGACY_DATA) {
            var old_file = File.new_for_path (Path.build_filename (Environment.get_home_dir (), legacy, filename));
            if (!old_file.query_exists ()) {continue;}
            try {
                old_file.copy (storage_file, FileCopyFlags.NONE);
                message ("Copied notes from %s", old_file.get_path ());
                return;
            } catch (Error e) {
                warning ("Could not copy notes from %s: %s", old_file.get_path (), e.message);
            }
        }
    }
}
