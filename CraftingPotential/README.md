# CraftingPotential

CraftingPotential compares reagent cost with the estimated return from selling a crafted item or its disenchant materials in WoW Forever.

## Install and use

1. Extract `CraftingPotential.zip` into `_forever_/Interface/AddOns/`. The installed TOC path is `AddOns/CraftingPotential/CraftingPotential.toc`.
2. Enable CraftingPotential and a compatible auction price add-on. Populate prices in that add-on.
3. Open one of your crafting professions and select a recipe. The panel shows its replacement material cost, finished item sale profit, and expected disenchant profit.
4. Expand **Recipes** to compare learned recipes that match the current profession filters. Click a column to sort and click it again to reverse the order.

Turn on **Writs only** to show learned recipes for Craftsman's Writ turn-in items in the open profession. It matches the 150 known delivery items regardless of which writs are in your bags or quest log. The list still follows the profession filters, and the selected recipe panel continues to follow your selection in WoW. The toggle is saved per character.

Click the price source to cycle through available add-ons. **Refresh** reads their latest available quotes. Drag the panel to move it. Use **Show Crafting Profit** next to the profession window to reopen the panel after closing it. The button and `/craftingpotential` both toggle the panel, and reopening a profession shows it again.

CraftingPotential discovers AuctionPriceLite, Auctionator, TradeSkillMaster, and Auctioneer builds that expose a supported price API. Other add-ons can register a pricing adapter through `CraftingPotential.RegisterPriceProvider`. See [the adapter contract](SOURCES.md#auction-price-providers).

Disenchant estimates appear automatically when the current character knows Enchanting. If you plan to send an item to an enchanter on your account, turn on **Enchanting alt**. The estimate accounts for binding restrictions it can identify. Price source and alt preference are saved per character.

## Estimates

The add-on prices each craft at current quoted reagent replacement cost, including ingredients you already have. Estimated proceeds on both paths use a 5% auction cut. Deposits, vendor prices, crafting procs, and time are excluded. Ranged baseline craft yields use their midpoint. Disenchant profit uses modeled material odds and average yields, so actual results vary.

A price gap, known stock shortage, missing item data, or unsupported recipe can leave the affected figure unavailable. Recipes with alternative required ingredients or currency requirements are outside this model. Auction quotes are market estimates, and a sale may take time or never happen. See [sources and model coverage](SOURCES.md).
