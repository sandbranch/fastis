// SPDX-License-Identifier: GPL-3.0-or-later
// SPDX-FileCopyrightText: 2026 sandbranch
//
// Fästis note positions. On Wayland only the compositor can place windows, so:
//  - when a Jorts note window is moved, report where it is to Fästis (SetPosition), which
//    saves the position with the note in saved_state.json;
//  - when a Jorts note window appears, ask Fästis where it belongs (GetPosition) and put
//    it there.
//  - keep a pinned note above other windows and on every workspace: asked for when the
//    window appears (GetPinned), and changed when Fästis says so (signal PinnedChanged).
// Fästis answers on its own D-Bus object <app path>/Positions; windows are named by their
// GtkApplicationWindow object path.

import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const APP_ID = 'io.github.sandbranch.Fastis';
const IFACE = 'io.github.sandbranch.Fastis.Positions';
const SAVE_DELAY_MS = 400;

export default class JortsPositions extends Extension {
    enable() {
        this._tracked = new Map();   // MetaWindow -> {ids, saveId, restoring}
        this._createdId = global.display.connect('window-created',
            (_display, window) => this._watch(window));
        for (const actor of global.get_window_actors())
            this._watch(actor.meta_window, true);
        this._pinnedId = Gio.DBus.session.signal_subscribe(null, IFACE, 'PinnedChanged',
            null, null, Gio.DBusSignalFlags.NONE,
            (_conn, sender, _path, _iface, _signal, params) => {
                const [windowPath, pinned] = params.deepUnpack();
                for (const window of this._tracked.keys()) {
                    if (window.get_gtk_window_object_path() === windowPath &&
                        window.get_gtk_unique_bus_name() === sender)
                        this._pin(window, pinned);
                }
            });
    }

    disable() {
        global.display.disconnect(this._createdId);
        Gio.DBus.session.signal_unsubscribe(this._pinnedId);
        for (const window of [...this._tracked.keys()])
            this._forget(window);
        this._tracked = null;
    }

    // gtk_* properties can arrive a moment after the window is created
    _watch(window, alreadyPlaced = false) {
        if (window.get_gtk_application_id() === APP_ID) {
            this._track(window, alreadyPlaced);
            return;
        }
        if (window.get_gtk_application_id() !== null)
            return;
        const id = window.connect('notify::gtk-application-id', () => {
            window.disconnect(id);
            if (window.get_gtk_application_id() === APP_ID)
                this._track(window, alreadyPlaced);
        });
    }

    _track(window, alreadyPlaced) {
        if (this._tracked.has(window))
            return;
        const state = {ids: [], saveId: 0, restoring: !alreadyPlaced};
        this._tracked.set(window, state);

        state.ids.push(window.connect('position-changed', () => this._queueSave(window)));
        state.ids.push(window.connect('unmanaging', () => {
            this._saveNow(window);
            this._forget(window);
        }));

        this._call(window, 'GetPinned', new GLib.Variant('(s)', [window.get_gtk_window_object_path()]),
            '(b)', reply => {
                if (reply && this._tracked?.has(window))
                    this._pin(window, reply.deepUnpack()[0]);
            });

        if (alreadyPlaced)
            return;

        this._call(window, 'GetPosition', new GLib.Variant('(s)', [window.get_gtk_window_object_path()]),
            '(bii)', reply => {
                if (!this._tracked?.has(window))
                    return;
                if (!reply) {
                    // Fästis did not answer: never overwrite its saved position with
                    // wherever the shell happened to place the window
                    state.restoring = false;
                    state.noAnswer = true;
                    return;
                }
                const [known, x, y] = reply.deepUnpack();
                if (known) {
                    window.move_frame(true, x, y);
                    // Placement may still run when the window is first shown; apply again
                    const shownId = window.connect('shown', () => {
                        window.disconnect(shownId);
                        window.move_frame(true, x, y);
                        state.restoring = false;
                    });
                    state.ids.push(shownId);
                    GLib.timeout_add(GLib.PRIORITY_DEFAULT, 1000, () => {
                        state.restoring = false;
                        return GLib.SOURCE_REMOVE;
                    });
                } else {
                    state.restoring = false;
                    this._queueSave(window);
                }
            });
    }

    _pin(window, pinned) {
        if (pinned) {
            window.make_above();
            window.stick();
        } else {
            window.unmake_above();
            window.unstick();
        }
    }

    _forget(window) {
        const state = this._tracked?.get(window);
        if (!state)
            return;
        for (const id of state.ids) {
            try {
                window.disconnect(id);
            } catch (e) {}
        }
        if (state.saveId)
            GLib.source_remove(state.saveId);
        this._tracked.delete(window);
    }

    _queueSave(window) {
        const state = this._tracked?.get(window);
        if (!state || state.restoring || state.noAnswer)
            return;
        if (state.saveId)
            GLib.source_remove(state.saveId);
        state.saveId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, SAVE_DELAY_MS, () => {
            state.saveId = 0;
            this._saveNow(window);
            return GLib.SOURCE_REMOVE;
        });
    }

    _saveNow(window) {
        const state = this._tracked?.get(window);
        if (!state || state.restoring || state.noAnswer)
            return;
        const rect = window.get_frame_rect();
        this._call(window, 'SetPosition',
            new GLib.Variant('(sii)', [window.get_gtk_window_object_path(), rect.x, rect.y]),
            null, () => {});
    }

    _call(window, method, params, replyType, callback) {
        const busName = window.get_gtk_unique_bus_name();
        const appPath = window.get_gtk_application_object_path();
        if (!busName || !appPath || !window.get_gtk_window_object_path()) {
            callback(null);
            return;
        }
        Gio.DBus.session.call(busName, `${appPath}/Positions`, IFACE, method, params,
            replyType ? new GLib.VariantType(replyType) : null,
            Gio.DBusCallFlags.NONE, 2000, null, (conn, res) => {
                try {
                    callback(conn.call_finish(res));
                } catch (e) {
                    // An older Fästis without positions, or it quit: nothing to do
                    callback(null);
                }
            });
    }
}
