/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

/**
 * sandbranch: superscript and subscript as Unicode characters (x², H₂O, Fe³⁺), which
 * every app shows and which sync as plain text. Markdown has no markup for them, and
 * Nextcloud Text none either. Unicode has raised forms of the digits, + − = ( ) and
 * most letters, lowered forms of the digits, + − = ( ) and some letters.
 */
namespace Jorts.Scripts {

    const string PLAIN_UP = "0123456789+-−=()abcdefghijklmnoprstuvwxyzABDEGHIJKLMNOPRTUVW";
    const string RAISED   = "⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁻⁼⁽⁾ᵃᵇᶜᵈᵉᶠᵍʰⁱʲᵏˡᵐⁿᵒᵖʳˢᵗᵘᵛʷˣʸᶻᴬᴮᴰᴱᴳᴴᴵᴶᴷᴸᴹᴺᴼᴾᴿᵀᵁⱽᵂ";
    const string PLAIN_DOWN = "0123456789+-−=()aehijklmnoprstuvx";
    const string LOWERED    = "₀₁₂₃₄₅₆₇₈₉₊₋₋₌₍₎ₐₑₕᵢⱼₖₗₘₙₒₚᵣₛₜᵤᵥₓ";

    /** The raised or lowered form of a character, or 0 if Unicode has none */
    public unichar convert (unichar c, bool up) {
        return swap (c, up ? PLAIN_UP : PLAIN_DOWN, up ? RAISED : LOWERED);
    }

    /** A raised or lowered character back to normal, or 0 if it is neither */
    public unichar plain (unichar c, bool up) {
        return swap (c, up ? RAISED : LOWERED, up ? PLAIN_UP : PLAIN_DOWN);
    }

    private unichar swap (unichar c, string from, string to) {
        int i = 0;
        unichar f;
        int fi = 0;
        while (from.get_next_char (ref fi, out f)) {
            if (f == c) {
                int ti = 0;
                unichar t = 0;
                for (int k = 0; k <= i; k++) {to.get_next_char (ref ti, out t);}
                return t;
            }
            i++;
        }
        return 0;
    }

    /** All raised (or lowered) characters, for the character card */
    public string all (bool up) {
        var s = new StringBuilder ();
        int i = 0;
        unichar c;
        unichar last = 0;
        var set = up ? RAISED : LOWERED;
        while (set.get_next_char (ref i, out c)) {
            if (c == last) {continue;}   // - and − share one
            if (s.len > 0) {s.append_c (' ');}
            s.append_unichar (c);
            last = c;
        }
        return s.str;
    }
}
