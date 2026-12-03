/*  
	Ensure shuffling is kinda OK
*/

public void test_randombag () {

	// Values for seed "0", forced for devel builds
	var test_bag = new Jorts.RandomBag ();

	try {
		print ("\n * Testing initial bag\n");
		assert_cmpstr (test_bag.flat (), CompareOperator.EQ, "Grape Orange Bubblegum Strawberry Cocoa Banana Mint Blueberry Lime Slate Latte");
		
	} catch (Error e) {
		critical (e.message);
	}

	try {
		print ("\n * Testing RandomBag.remove(BLUEBERRY)\n");
		test_bag.remove (Jorts.Themes.BLUEBERRY);
		assert_cmpstr (test_bag.flat (), CompareOperator.EQ, "Grape Orange Bubblegum Strawberry Cocoa Banana Mint Lime Slate Latte");

	} catch (Error e) {
		critical (e.message);
	}

	try {
		print ("\n * Testing RandomBag.remove(GOLDEN)\n");
		test_bag.remove (Jorts.Themes.GOLDEN);
		assert_cmpstr (test_bag.flat (), CompareOperator.EQ, "Grape Orange Bubblegum Strawberry Cocoa Banana Mint Lime Slate Latte");

	} catch (Error e) {
		critical (e.message);
	}


	try {
		print ("\n * Testing RandomBag.next_theme()\n");
		var next_theme = test_bag.next_theme ();
		assert_cmpstr (next_theme.to_nicename (), CompareOperator.EQ, "Grape");
		assert_cmpstr (test_bag.flat (), CompareOperator.EQ, "Orange Bubblegum Strawberry Cocoa Banana Mint Lime Slate Latte");

	} catch (Error e) {
		critical (e.message);
	}

	try {
		print ("\n * Testing RandomBag.shuffle()\n");
		test_bag.shuffle ();
		assert_cmpstr (test_bag.flat (), CompareOperator.NE, "Orange Bubblegum Strawberry Cocoa Banana Mint Lime Slate Latte");

	} catch (Error e) {
		critical (e.message);
	}

	foreach (var theme in Jorts.Themes.all ()) {
		test_bag.next_theme ();
	}

	test_bag.flat ();
}

public int main (string[] args) {
	Test.init (ref args);

	Test.add_func ("/test_randombag", test_randombag);
	return Test.run ();
}