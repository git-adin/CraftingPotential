# Pricing and disenchant model sources

## Craftsman's Writ delivery items

`WritItems.lua` contains the 150 crafted output IDs in the WritCrateLite catalog at revision `59c7f78`. WritCrateLite adapts its writ requirements from Craftman's Helper (GPL-3.0). This filter uses only the delivery item IDs. [WritCrateLite catalog](https://github.com/git-adin/WritCrateLite/blob/59c7f78/WritCrateLite/Writs.lua) · [Craftman's Helper catalog](https://github.com/emsw0rth/craftmanshelper/blob/main/CraftmansHelper/Data/Writs.lua)

## Disenchant outcomes

The compact bands in `Disenchant.lua` use item quality, item level, and weapon or armor class. The item-level splits and the observed uncommon, rare, and epic outcomes are transcribed from [BootyBayBroker's WoW Forever disenchant odds and evidence](https://bootybaybroker.com/forever/crafting/disenchant), which identifies Forever client build 1.60.1.70755 for its band data. Quantities explicitly ranged by the source use their midpoint. Every output's probability is multiplied by its modeled mean quantity and one-unit material price; the model applies the planned 5% auction cut, multiplies by the midpoint craft output quantity, and subtracts full replacement-cost reagents.

BootyBayBroker labels rare item levels 5–15 (both classes), rare weapon levels 16–20, and epic weapon Nexus Crystal results as inferred. Those rows are retained as estimates and are identified as such by the DE reason label. Item levels and class bands are checked against [Legacy of Warcraft's Forever disenchanting table](https://legacyofwarcraft.com/db/forever/professions/disenchanting.html); that page explicitly notes its outcome quantities are classic 1.12 modeled data mapped onto Forever client bands. The [WoW-Professions Forever guide](https://www.wow-professions.com/forever/disenchanting-guide) is a cross-check for broad material progression and advises that its displayed user-level bands differ from item-level bands. It is not used to override the client item-level brackets.

The model uses Greater Magic Essence for uncommon weapons at item levels 21–30, consistent with recorded Forever results. At levels 36–40 it uses Greater Mystic Essence, matching MaxDPS's live-game results and the Classic reference. Published datasets disagree on some other uncommon results and rare crystal drops. The estimates use the listed bands as a baseline. [Recorded weapon disenchants](https://github.com/ClassicWoWCommunity/forever-bugs/issues/351) · [MaxDPS Forever results](https://maxdps.com/forever/professions/enchanting)

The Magic and Mystic crafted wands are excluded from disenchant estimates based on reported client behavior. The Novice's Practice Wand is excluded as well. [Blackthornes Tradeskills Forever changelog](https://www.curseforge.com/wow/addons/blackthornes-tradeskills/files/9556365) · [Client item flags for build 1.60.1.71309](https://github.com/APGM82/DisenchantForever/blob/main/DisenchantForever/NoDisenchant.lua) · [Novice's Practice Wand](https://www.wowhead.com/forever/item=247789/novices-practice-wand)

Where evidence is absent, the addon reports the disenchant path unavailable. Unsupported quality, class, non-equipment armor items, missing item data, and item levels outside listed bands are not extrapolated. Shields and off-hand holdable items use the weapon outcome tables; this follows the source's weapon-versus-armor categorization where a distinct shield table is not provided. Fishing poles are excluded because the Classic item page identifies them as not disenchantable; weapon subclass ID 20 identifies fishing poles in the [item type reference](https://warcraft.wiki.gg/wiki/API_TYPE_itemType).

## Auction price providers

- AuctionPriceLite uses its public `GetItemPrice` and optional `GetItemCost` API. `GetItemCost` is preferred so a known short stock result prevents a false complete estimate; a missing stock result can fall back to its known unit minimum price.
- Auctionator uses `Auctionator.API.v1.GetAuctionPriceByItemID`.
- TradeSkillMaster uses `TSM_API.GetCustomPriceValue("DBMinBuyout", "i:<itemID>")`.
- Auctioneer is detected only when `AucAdvanced.API.GetMarketValue` exists. Its callable item-link API is used by a [legacy TradeSkillMaster integration](https://github.com/dranelol/Interface/blob/master/AddOns/TradeSkillMaster/TradeSkillMaster.lua). CraftingPotential uses `C_Item.GetItemInfo(itemID)` to obtain the link, then reads Auctioneer market value; this is a market-value basis, not a lowest-buyout quote. Compatible Auctioneer versions are required, and item links load asynchronously when not cached.

Third-party adapters can register with `CraftingPotential.RegisterPriceProvider({ id, name, available, quote })`. `quote(itemID, quantity)` returns total price in copper and optionally a known stock count. Providers should return nil when no valid estimate exists; invalid, non-finite, nonpositive, secret, or insufficient-stock prices make the dependent path unavailable.

The price sources are market estimates, not purchase guarantees. This model excludes auction deposits and time, ignores bonus procs, and values reagents at replacement cost even if the player already owns them.
