# Forever client validation

The Forever 1.60.1.71346 installation uses interface 16001. The player screenshot of 0.1.0 shows the selected recipe, AuctionPriceLite estimates, the active Enchanting-alt setting, and a populated recipe list. It also shows crowded controls and a translucent list. Live visual verification of the 0.1.1 panel is pending.

The offline integration test drove the AuctionPriceLite 0.3.6 Lua implementation through a simulated scan. Its tested runtime file matches the installed copy by SHA-256.

In a logged-in Forever client with the packaged add-on enabled, verify that:

1. `/dump select(4, GetBuildInfo())` prints 16001.
2. Opening a crafting profession shows the panel, switching recipes and applying filters update both views, and closing Professions hides the panel. Expand the recipe list, reverse the profit sort and verify blank estimates stay at the bottom. Confirm the panel remains reachable with the profession window maximized.
3. With AuctionPriceLite prices present, compare the reagent cost and finished item sale profit for a known multi-output recipe to its scanned prices. Switch providers if another compatible add-on is installed.
4. Compare eligible gear with and without Enchanting. Toggle Enchanting alt on a non-enchanter, verify a bound output cannot use the alt, and reload to check preference persistence.
5. Select recipes and use the native craft controls normally with the panel open. Check for Lua and blocked-action errors, including while opening and closing the panel in combat if the client allows Professions to be opened then.
6. In Blacksmithing, toggle **Writs only** and check that learned turn-in items such as Mithril Spurs and Big Bronze Knife stay listed. Switch to a profession with no matching recipes, then reload and check that the setting persists.
7. Close the profit panel with its X and reopen it with **Show Crafting Profit** beside the profession frame. Close it again, then close and reopen Professions. Verify the panel returns and the button is reachable in both window sizes.
