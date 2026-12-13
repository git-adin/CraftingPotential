"""Exercise pricing, cost, auction profit, and modeled disenchant paths in Lua 5.1."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "CraftingPotential"
sys.path.insert(0, str(ROOT / ".tools"))
sys.path.insert(0, str(ROOT.parents[1] / ".tools"))

from lupa.lua51 import LuaRuntime


class ProfitTests(unittest.TestCase):
    def setUp(self):
        self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.ns = self.lua.table()
        self.lua.execute('''
            secret = {}
            function issecretvalue(value) return value == secret end
            prices = {}
            shortages = {}
            local ns = ...
            function ns.QueueRefresh() refreshes = (refreshes or 0) + 1 end
            ''', self.ns)
        self.lua.globals().ns = self.ns
        self.lua.execute('''
            AuctionPriceLite = {
                GetItemPrice = function(id) return 10 end,
                GetItemCost = function(id, quantity)
                    if shortages[id] then return nil, shortages[id] end
                    if prices[id] then return prices[id] * quantity, quantity end
                end,
            }
            Auctionator = { API = { v1 = {
                GetAuctionPriceByItemID = function(_, id) return id == 1 and 12 end,
            } } }
            TSM_API = { GetCustomPriceValue = function(_, item) return 15 end }
            ''')
        for filename in ("Prices.lua", "Disenchant.lua", "Profit.lua"):
            source = (ADDON / filename).read_text(encoding="utf-8")
            self.lua.execute(source, "CraftingPotential", self.ns)
        self.lua.execute('''
            prices[1], prices[2], prices[200] = 10, 40, 200
            prices[10940], prices[10938] = 10, 20
            mockProvider = {
                id = "mock", name = "Mock", available = function() return true end,
                quote = function(id, quantity)
                    if shortages[id] then return nil, shortages[id] end
                    local unit = prices[id]
                    if unit then return unit * quantity, quantity end
                end,
            }
            assert(ns.RegisterPriceProvider(mockProvider))
            provider = ns.GetProvider("mock")
            ''', self.ns)

    def test_provider_discovery_preference_and_registration_signal(self):
        names = [self.ns.GetProviders()[i].id for i in range(1, len(self.ns.GetProviders()) + 1)]
        self.assertEqual(names, ["auctionpricelite", "auctionator", "tsm", "mock"])
        self.assertEqual(self.ns.GetProvider("mock").id, "mock")
        self.assertEqual(self.lua.globals().refreshes, 1)
        self.assertIsNone(self.lua.globals().CraftingPotentialDB)

    def test_auctioneer_adapter_waits_for_item_link_then_uses_market_value(self):
        self.lua.execute('''
            links = {}
            requested = 0
            ns.RequestItemData = function(itemID) requested = requested + 1 end
            C_Item = { GetItemInfo = function(itemID) return "Test", links[itemID] end }
            AucAdvanced = { API = { GetMarketValue = function(link)
                assert(link == "item:9")
                return 25
            end } }
            local auctioneer = ns.GetProvider("auctioneer")
            assert(auctioneer and auctioneer.id == "auctioneer")
            local amount = ns.QuotePrice(auctioneer, 9, 2)
            assert(amount == nil and requested == 1)
            links[9] = "item:9"
            amount = ns.QuotePrice(auctioneer, 9, 2)
            assert(amount == 50)
        ''', self.ns)

    def test_real_auctionpricelite_checkout_stock_and_unit_quotes(self):
        auction_checkout = ROOT.parent / "AuctionPriceLite"
        addon_dir = auction_checkout / "AuctionPriceLite"
        if not (addon_dir / "AuctionPriceLite.toc").is_file():
            self.skipTest("AuctionPriceLite checkout is not available")

        lua = LuaRuntime(unpack_returned_tuples=True)
        lua.execute((auction_checkout / "tests" / "wow_mock.lua").read_text(encoding="utf-8"))
        lua.execute('''
            date = os.date
            GetServerTime = function() return 10000 end
            IsShiftKeyDown = function() return false end
            GetCurrentRegion = function() return 1 end
            UnitFactionGroup = function() return "Horde" end
            C_GameRules = { GetCurrentGameModeRecordID = function() return 15 end }
            AuctionPriceLiteDB = { snapshots = { ["1:15:Horde"] = {
                prices = { [1] = 45, [2] = 80 },
                stock = { [1] = { { 45, 1 } }, [2] = { { 80, 3 } } },
            } } }
            ''')
        for line in (addon_dir / "AuctionPriceLite.toc").read_text(encoding="utf-8").splitlines():
            entry = line.strip().replace("\\", "/")
            if entry and not entry.startswith("#") and entry.endswith(".lua"):
                source = (addon_dir / entry).read_text(encoding="utf-8")
                lua.execute(source, "AuctionPriceLite", lua.table())
        lua.execute('Fire("ADDON_LOADED", "AuctionPriceLite"); Fire("PLAYER_ENTERING_WORLD")')

        namespace = lua.table()
        for filename in ("Prices.lua", "Disenchant.lua", "Profit.lua"):
            source = (ADDON / filename).read_text(encoding="utf-8")
            lua.execute(source, "CraftingPotential", namespace)
        lua.globals().ns = namespace
        lua.execute('''
            local provider = ns.GetProvider("auctionpricelite")
            local total, found = ns.QuotePrice(provider, 2, 2)
            assert(total == 160 and found == 2)
            total, found, reason = ns.QuotePrice(provider, 1, 2)
            assert(total == nil and found == 1 and reason == "Insufficient auction stock.")
        ''', namespace)

    def test_estimates_replacement_cost_sale_profit_and_de_expected_value(self):
        self.lua.execute('''
            recipe = {
                outputID = 200, minOutput = 2, maxOutput = 4,
                reagents = { [1] = 2, [2] = 1 },
                item = { quality = 2, level = 10, classID = 4, bindType = 0, equipLoc = "INVTYPE_CHEST" },
            }
            result = ns.Estimate(recipe, provider, "character")
            assert(result.cost == 60)
            assert(result.sale == 510) -- 3 outputs × 200 copper × 95%, less 60 cost
            assert(math.abs(result.disenchant - (-8.7)) < 0.0001)
            assert(result.disenchantReason == "Estimated disenchant odds.")
            ''', self.ns)

    def test_invalid_prices_short_stock_and_unpriced_possible_outcome_void_path(self):
        self.lua.execute('''
            shortages[1] = 1
            local result = ns.Estimate({ outputID = 200, minOutput = 1,
                reagents = { [1] = 2 }, item = { quality = 2, level = 10, classID = 4, equipLoc = "INVTYPE_CHEST" } }, provider, "character")
            assert(result.cost == nil and result.costReason:find("Insufficient auction stock", 1, true))
            assert(result.sale == nil and result.disenchant == nil)
            shortages[1] = nil
            prices[10938] = nil
            result = ns.Estimate({ outputID = 200, minOutput = 1, reagents = {},
                item = { quality = 2, level = 10, classID = 4, equipLoc = "INVTYPE_CHEST" } }, provider, "character")
            assert(result.sale ~= nil and result.disenchant == nil)
            assert(result.disenchantReason:find("Unpriced disenchant material", 1, true))
            local invalid = { id = "invalid", name = "Invalid", quote = function() return secret end }
            assert(ns.RegisterPriceProvider(invalid))
            local amount = ns.QuotePrice(invalid, 1, 1)
            assert(amount == nil)
            ''', self.ns)

    def test_bound_sale_output_alt_eligibility_and_inferred_label(self):
        self.lua.execute('''
            local bop = { outputID = 200, minOutput = 1, reagents = {},
                item = { quality = 2, level = 10, classID = 4, bindType = 1, equipLoc = "INVTYPE_CHEST" } }
            local result = ns.Estimate(bop, provider, "character")
            assert(result.sale == nil and result.saleReason:find("Bound outputs", 1, true))
            assert(result.disenchant ~= nil)
            result = ns.Estimate(bop, provider, "alt")
            assert(result.disenchant == nil and result.disenchantReason:find("cannot receive", 1, true))
            result = ns.Estimate({ outputID = 200, minOutput = 1, reagents = {},
                item = { quality = 3, level = 12, classID = 2, subclassID = 7,
                    bindType = 0, equipLoc = "INVTYPE_WEAPON" } }, provider, "character")
            assert(result.disenchantReason:find("inferred", 1, true))
        ''', self.ns)

    def test_forever_uncommon_weapon_essence_differs_from_armor(self):
        self.lua.execute('''
            prices[11083], prices[10939], prices[11082], prices[11084] = 100, 500, 1000, 200
            local weapon = { quality = 2, level = 30, classID = 2, bindType = 2, equipLoc = "INVTYPE_WEAPON" }
            local armor = { quality = 2, level = 30, classID = 4, bindType = 2, equipLoc = "INVTYPE_CHEST" }
            local weaponValue = ns.ExpectedDisenchantValue(weapon, provider, "character")
            local armorValue = ns.ExpectedDisenchantValue(armor, provider, "character")
            assert(math.abs(weaponValue - 602.5 * 0.95) < 0.0001)
            assert(math.abs(armorValue - 422.5 * 0.95) < 0.0001)

            prices[11288], prices[10940], prices[10978] = 700, 100, 200
            local wand = { outputID = 11288, minOutput = 1, reagents = {},
                item = { quality = 2, level = 23, classID = 2, subclassID = 19, bindType = 2,
                    equipLoc = "INVTYPE_RANGEDRIGHT" } }
            local result = ns.Estimate(wand, provider, "character")
            assert(result.sale == 665 and result.disenchant == nil)
            assert(result.disenchantReason:find("crafted wand", 1, true))
        ''', self.ns)

    def test_unknown_pending_and_non_item_output_are_unavailable(self):
        self.lua.execute('''
            local pending = ns.Estimate({ outputID = 200, minOutput = 1,
                reagents = {}, item = nil }, provider, nil)
            assert(pending.cost == 0 and pending.sale == nil and pending.disenchant == nil)
            local unsupported = ns.Estimate({ outputID = 0, minOutput = 1,
                reagents = {}, item = { quality = 5, level = 100, classID = 2 } }, provider, "character")
            assert(unsupported.sale == nil and unsupported.disenchant == nil)
            assert(unsupported.saleReason:find("not a marketable item", 1, true))
        ''', self.ns)


if __name__ == "__main__":
    unittest.main()
