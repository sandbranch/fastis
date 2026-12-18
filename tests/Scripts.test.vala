/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2026 sandbranch
 */

void test_convert () {
    assert (Jorts.Scripts.convert ('2', true) == '²');
    assert (Jorts.Scripts.convert ('2', false) == '₂');
    assert (Jorts.Scripts.convert ('n', true) == 'ⁿ');
    assert (Jorts.Scripts.convert ('-', true) == '⁻');
    assert (Jorts.Scripts.convert ('+', false) == '₊');
    assert (Jorts.Scripts.convert ('W', true) == 'ᵂ');
    // Unicode has no raised q, no lowered b
    assert (Jorts.Scripts.convert ('q', true) == 0);
    assert (Jorts.Scripts.convert ('b', false) == 0);
}

void test_plain () {
    assert (Jorts.Scripts.plain ('²', true) == '2');
    assert (Jorts.Scripts.plain ('₂', false) == '2');
    assert (Jorts.Scripts.plain ('⁻', true) == '-');
    assert (Jorts.Scripts.plain ('2', true) == 0);
    // A lowered character is not raised
    assert (Jorts.Scripts.plain ('₂', true) == 0);
}

void test_all () {
    var up = Jorts.Scripts.all (true);
    assert (up.has_prefix ("⁰ ¹ ² ³"));
    assert (up.split (" ").length == 59);   // the two minus signs share one
    assert (Jorts.Scripts.all (false).split (" ").length == 32);
}

void main (string[] args) {
    Test.init (ref args);
    Test.add_func ("/scripts/convert", test_convert);
    Test.add_func ("/scripts/plain", test_plain);
    Test.add_func ("/scripts/all", test_all);
    Test.run ();
}
