// SPDX-License-Identifier: GPL-3.0-or-later
// SPDX-FileCopyrightText: 2026 sandbranch
//
// Fästis note positions. On Wayland only the compositor can place windows, so:
//  - when a note window is moved, report where it is to Fästis (SetPosition), which
//    saves the position with the note;
//  - when a note window appears, ask Fästis where it belongs (GetPosition) and put
//    it there;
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
// How long after a note is placed its own moves are taken as the shell's placement
const SETTLE_MS = 1000;

export default class FastisPositions extends Extension {
    enable() {
        this._cancellable = new Gio.Cancellable();
        this._tracked = new Map();   // MetaWindow -> state, see _track
        this._waiting = new Set();   // windows whose application id has not arrived yet
        global.display.connectObject('window-created',
            (_display, window) => this._watch(window), this);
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
        this._cancellable.cancel();
        this._cancellable = null;
        global.display.disconnectObject(this);
        Gio.DBus.session.signal_unsubscribe(this._pinnedId);
        for (const window of this._waiting)
            window.disconnectObject(this);
        this._waiting = null;
        for (const window of [...this._tracked.keys()])
            this._forget(window);
        this._tracked = null;
    }

    // gtk_* properties can arrive a moment after the window is created, and not
    // together: the application id can come before the window's object path, which
    // every call to Fästis names. A note is tracked once it has both.
    _watch(window, alreadyPlaced = false) {
        const appId = window.get_gtk_application_id();
        if (appId !== null && appId !== APP_ID)
            return;
        if (appId === APP_ID && window.get_gtk_window_object_path() !== null) {
            this._track(window, alreadyPlaced);
            return;
        }
        this._waiting.add(window);
        const check = () => {
            const id = window.get_gtk_application_id();
            if (id !== null && id !== APP_ID) {
                this._stopWaiting(window);
            } else if (id === APP_ID && window.get_gtk_window_object_path() !== null) {
                this._stopWaiting(window);
                this._track(window, alreadyPlaced);
            }
        };
        window.connectObject(
            'notify::gtk-application-id', check,
            'notify::gtk-window-object-path', check,
            'unmanaging', () => this._stopWaiting(window),
            this);
    }

    _stopWaiting(window) {
        window.disconnectObject(this);
        this._waiting.delete(window);
    }

    _track(window, alreadyPlaced) {
        if (this._tracked.has(window))
            return;
        // restore: owner of the one-off 'shown' handler; settleId: the SETTLE_MS timer
        const state = {saveId: 0, settleId: 0, restore: {}, restoring: !alreadyPlaced, noAnswer: false};
        this._tracked.set(window, state);

        window.connectObject(
            'position-changed', () => this._queueSave(window),
            'unmanaging', () => {
                this._saveNow(window);
                this._forget(window);
            },
            state);

        this._call(window, 'GetPinned', new GLib.Variant('(s)', [window.get_gtk_window_object_path()]),
            '(b)', reply => {
                if (reply)
                    this._pin(window, reply.deepUnpack()[0]);
            });

        if (alreadyPlaced)
            return;

        this._call(window, 'GetPosition', new GLib.Variant('(s)', [window.get_gtk_window_object_path()]),
            '(bii)', reply => {
                if (!reply) {
                    // Fästis did not answer: never overwrite its saved position with
                    // wherever the shell happened to place the window
                    state.restoring = false;
                    state.noAnswer = true;
                    return;
                }
                const [known, x, y] = reply.deepUnpack();
                if (!known) {
                    state.restoring = false;
                    this._queueSave(window);
                    return;
                }
                window.move_frame(true, x, y);
                // Placement may still run when the window is first shown; apply again
                window.connectObject('shown', () => {
                    window.disconnectObject(state.restore);
                    window.move_frame(true, x, y);
                    state.restoring = false;
                }, state.restore);
                state.settleId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, SETTLE_MS, () => {
                    state.settleId = 0;
                    state.restoring = false;
                    return GLib.SOURCE_REMOVE;
                });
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
        const state = this._tracked.get(window);
        if (!state)
            return;
        window.disconnectObject(state);
        window.disconnectObject(state.restore);
        if (state.saveId)
            GLib.source_remove(state.saveId);
        if (state.settleId)
            GLib.source_remove(state.settleId);
        this._tracked.delete(window);
    }

    _queueSave(window) {
        const state = this._tracked.get(window);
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
        const state = this._tracked.get(window);
        if (!state || state.restoring || state.noAnswer)
            return;
        const rect = window.get_frame_rect();
        this._call(window, 'SetPosition',
            new GLib.Variant('(sii)', [window.get_gtk_window_object_path(), rect.x, rect.y]),
            null, () => {});
    }

    // callback gets the reply, or null if Fästis did not answer. It is not called at all
    // once the extension is disabled or the window is gone.
    _call(window, method, params, replyType, callback) {
        const busName = window.get_gtk_unique_bus_name();
        const appPath = window.get_gtk_application_object_path();
        if (!busName || !appPath || !window.get_gtk_window_object_path()) {
            callback(null);
            return;
        }
        Gio.DBus.session.call(busName, `${appPath}/Positions`, IFACE, method, params,
            replyType ? new GLib.VariantType(replyType) : null,
            Gio.DBusCallFlags.NONE, 2000, this._cancellable, (conn, res) => {
                let reply = null;
                try {
                    reply = conn.call_finish(res);
                } catch (e) {
                    if (e.matches(Gio.IOErrorEnum, Gio.IOErrorEnum.CANCELLED))
                        return;
                    // Otherwise an older Fästis without positions, or it quit
                }
                if (this._tracked.has(window))
                    callback(reply);
            });
    }
}
