/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText:  2017-2024 Lains
 *                          2025 Contributions from the ellie_Commons community (github.com/ellie-commons/)
 *                          2025-2026 Stella & Charlie (teamcons.carrd.co)
 */

 /**
  * To keep new themes fresh, the {@link Jorts.NoteManager} delegates choosing random themes to this object.
  *
  * We use the Tetris approach of having a bag with every color shuffled, minus the last color picked from previous bag.
  *
  * This approach avoids "unfair" randomness where the same colors show up again and again. Currently the worst case scenario is a COLOR1 - COLOR2 - COLOR1 serie.
  *
  * @param optionally a seed can be set for testing purposes 
  */
public class Jorts.RandomBag : Object {

    private Rand random_generator;
    private Gee.LinkedList<Jorts.Themes> current_bag;

    public RandomBag (int? seed = null) {
        if (seed != null) {
            random_generator = new Rand.with_seed (seed);

        } else {
            random_generator = new Rand ();
        }

        current_bag = new Gee.LinkedList<Jorts.Themes> ();
        new_bag ();
    }

    /**
     * A bag of shuffled themes, skipping the last that came out before
     *
     * This way we do not get two colors in succession
     *
     * @param optionally a theme to skip when making a new bag
     */
    private void new_bag (Themes? skipped_theme = null) {
        debug ("New bag required");
        current_bag.clear ();

        foreach (var theme in Jorts.Themes.all ()) {
            if ((skipped_theme != null) && (theme == skipped_theme)) {
                continue;
            }

            current_bag.add (theme);
        }

        shuffle ();
    }

    /**
     * I CAST DURSTENFELD ALGORITHM
     *
     * https://en.wikipedia.org/wiki/Fisher%E2%80%93Yates_shuffle
     */
    public void shuffle () {
        int random_index_before_i;
        Themes random_theme_before_i;
        Themes last_untouched;

        for (var i = current_bag.size - 1; i > 0; i--) {
            random_index_before_i = random_generator.int_range (0, i + 1); // End excluded, we get only till i
            random_theme_before_i = current_bag[random_index_before_i];
            last_untouched = current_bag[i];

            // Swap
            current_bag.remove_at (random_index_before_i);
            current_bag.insert (random_index_before_i, last_untouched);
            current_bag.remove_at (i);
            current_bag.insert (i, random_theme_before_i);
        }
    }

    /**
     * Pull the next one in the queue
     *
     * This is safe, you dont need to worry about how much is left in the bag
     *
     * @return a {Jorts.Themes} that can be used as theme for a sticky note.
     */
    public Themes next_theme () {
        debug ("NEXT THEME");

        // Empty bag? Make a new one on the spot
        // This shouldnt occur but id rather have it just in case
        if (current_bag.size == 0) {
            new_bag ();
            return current_bag.poll_head ();
        }

        // End of bag?
        if (current_bag.size == 1) {
            var last_theme_in_bag = current_bag.poll_head ();
            new_bag (last_theme_in_bag);
            return last_theme_in_bag;
        }

        // Just get the next in the queue
        var next = current_bag.first ();
        current_bag.remove_at (0);

        return next;
    }

    /**
     * Remove from the current bag
     * 
     * This is safe, you dont need to worry about how much is left in the bag
     */
    public void remove (Themes to_remove) {
        debug ("Removing %s (Already present)", to_remove.to_nicename ());
        current_bag.remove (to_remove);

        // Was that the last one? New bag then
        if (current_bag.size == 0) {
            new_bag (to_remove);
        }
    }

    /**
     * Debugging purposes only
     */
    public string flat () {
        string flat_list = "";

        foreach (var theme in current_bag) {
            flat_list += theme.to_nicename () + " ";
        }

        print ("Current bag content: %s\n", flat_list);
        return flat_list.chomp ();
    }
}
