/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

 /**
  * To avoid 
  *
  * 
  */
public class Jorts.RandomBag : Object {

    private Rand random_generator;
    private Gee.ArrayList<Jorts.Themes> bag_themes;

    construct {
        random_generator = new Rand ();
        bag_themes = new_bag ();
    }

    /**
     * A bag of shuffled themes, skipping the last that came out before
     *
     * This way we do not get two colors in succession
     */
    private Gee.ArrayList<Themes> new_bag (Themes? skipped_theme = null) {
        Gee.ArrayList<Jorts.Themes> themes = new Gee.ArrayList<Jorts.Themes>.wrap (Jorts.Themes.all ());

        if (skipped_theme != null) {
            themes.remove (skipped_theme);
        }

        shuffle (ref themes);

        print ("NEW BAG ");
        foreach (var item in themes) {
            print (item.to_nicename () + " ");
        }
        print ("\n");

        return themes;
    }    

    /**
     * I CAST DURSTENFELD ALGORITHM
     *
     * https://en.wikipedia.org/wiki/Fisher%E2%80%93Yates_shuffle
     */
    private void shuffle (ref Gee.ArrayList<Themes> list) {
        int random_index_before_i;
        Themes random_theme_before_i;
        Themes last_untouched;

        print ("SHUFFLE TIME: ");
        foreach (var item in list) {
            print ("%s ", item.to_nicename ());
        }
        print ("\n");

        for (var i = list.size - 1; i > 0; i--) {
            print ("Shuffle %i: ", i);

            random_index_before_i = random_generator.int_range (0, i + 1); // End excluded, we get only till i
            random_theme_before_i = list[random_index_before_i];
            last_untouched = list[i];

            print ("Switching %i with %i", random_index_before_i, i);

            // Swap
            list.remove_at (random_index_before_i);
            list.insert (random_index_before_i, last_untouched);
            list.remove_at (i);
            list.insert (i, random_theme_before_i);
            
            print (" RESULT: ");
            foreach (var item in list) {
                print ("%s ", item.to_nicename ());
            }
            print ("\n");
        }

        print ("\n");
    }

    public Themes next_theme () {

        print ("NEXT ");
        foreach (var item in bag_themes) {
            print (item.to_nicename () + " ");
        }
        print ("\n");

        if (bag_themes.size == 1) {
            var last_theme_in_bag = bag_themes.first ();
            bag_themes = new_bag (last_theme_in_bag);

            return last_theme_in_bag;
        }

        var next = bag_themes.first ();
        bag_themes.remove_at (0);

        return next;
    }

    public void remove (Themes to_remove) {

        if (bag_themes.size > 1) {
            bag_themes.remove (to_remove);
        }
        
        var last_theme_in_bag = bag_themes.first ();
        bag_themes = new_bag (last_theme_in_bag);
    }
}
