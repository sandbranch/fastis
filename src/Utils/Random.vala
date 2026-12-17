/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

namespace Jorts.Utils {


    /**
     * Placeholders for titles
     *
     * @return a localized whimsy string
     */
    public string random_title () {
        // sandbranch: a plain title instead of a random whimsical one
        return _("New note");
    }

    /**
     * Generates emotes for the emote menu button
     * Optionally, skips one (typically the one to change from)
     * 
     * @param Optionally an emote to skip.
     * @return A random emote we can use.
     */
    public string random_emote (string? skip_emote = null) {
        // sandbranch: one steady emoji icon instead of a random one
        return "face-smile-symbolic";
    }

}
