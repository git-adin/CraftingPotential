"""Load the install manifest and drive selection, cached prices, and client events."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "CraftingPotential"
AUCTION = ROOT.parent / "AuctionPriceLite"
sys.path[:0] = [str(ROOT / ".tools"), str(ROOT.parents[1] / ".tools")]

from lupa.lua51 import LuaRuntime


def load_addon(lua, folder):
    namespace = lua.table()
    toc = folder / (folder.name + ".toc")
    for line in toc.read_text(encoding="utf-8-sig").splitlines():
        entry = line.strip()
        if entry.endswith(".lua") and not entry.startswith("#"):
            path = folder / entry
            lua.execute(path.read_text(encoding="utf-8"), folder.name, namespace, name=f"@{path}")
    return namespace


class AddonTests(unittest.TestCase):
    def test_profession_events_and_live_recipe_data_flow(self):
        lua = LuaRuntime()
        lua.execute((ROOT / "tests/wow_mock.lua").read_text(encoding="utf-8"))
        lua.globals().cp = load_addon(lua, ADDON)
        lua.execute(r'''
            function cp.Render(view) lastView = view; renders = (renders or 0) + 1 end
            function cp.RenderToggle(anchor, open, onClick) toggleAnchor, toggleOpen, toggleClick = anchor, open, onClick end
            Fire("ADDON_LOADED", "OtherAddon")
            assert(SlashCmdList.CRAFTINGPOTENTIAL == nil and CraftingPotentialSettings == nil)
            Fire("ADDON_LOADED", "CraftingPotential")
            assert(SLASH_CRAFTINGPOTENTIAL1 == "/craftingpotential")
            SlashCmdList.CRAFTINGPOTENTIAL()
            assert(lastMessage:find("open a crafting profession", 1, true))
            assert(lastView == nil and CraftingPotentialSettings.enchantingAlt == false)

            OpenProfession()
            Flush()
            assert(lastView.selected.recipe.name == "Test Robe")
            assert(toggleAnchor == ProfessionsFrame and toggleOpen)
            assert(lastView.selected.recipe.reagents[1] == 3)
            assert(lastView.selected.recipe.reagents[6] == nil)
            assert(#lastView.rows == 3 and lastView.selected.estimate.cost == nil)
            assert(requestCount[100] == 1)
            assert(lastView.disenchantMode == nil)

            AuctionPriceLite = { GetItemPrice = function(id) return prices[id] end }
            EventRegistry:TriggerEvent("AuctionPriceLite.PricesChanged")
            Flush()
            assert(lastView.provider.id == "auctionpricelite")
            assert(lastView.selected.estimate.cost == 300 and lastView.selected.estimate.sale == nil)

            itemReady = true
            Fire("ITEM_DATA_LOAD_RESULT", 100, true)
            Flush()
            assert(lastView.selected.estimate.sale == 840)
            assert(lastView.selected.estimate.disenchant == nil)
            lastView.onAlt(true)
            Flush()
            assert(CraftingPotentialSettings.enchantingAlt and lastView.disenchantMode == "alt")
            assert(type(lastView.selected.estimate.disenchant) == "number")

            knowsDisenchant = true
            Fire("SPELLS_CHANGED")
            Flush()
            assert(lastView.disenchantMode == "character")
            lastView.onAlt(false)
            Flush()
            assert(lastView.disenchantMode == "character")

            selectedID = 102
            EventRegistry:TriggerEvent("ProfessionsRecipeListMixin.Event.OnRecipeSelected")
            Flush()
            assert(lastView.selected.recipe.name == "Enchant Gloves")
            assert(lastView.selected.estimate.cost == 100)
            assert(lastView.selected.estimate.sale == nil and lastView.selected.estimate.disenchant == nil)

            selectedID = 103
            EventRegistry:TriggerEvent("Professions.RecipeSelected")
            Flush()
            assert(lastView.selected.recipe.costReason and lastView.selected.estimate.cost == nil)
            filteredIDs = {101}
            Fire("TRADE_SKILL_LIST_UPDATE")
            Flush()
            assert(#lastView.rows == 1)

            local node = { GetData = function() return {recipeInfo = C_TradeSkillUI.GetRecipeInfo(101)} end }
            local tree = { EnumerateEntireRange = function() return ipairs({node, node}) end }
            page.RecipeList = { ScrollBox = { GetDataProvider = function() return tree end } }
            C_TradeSkillUI.GetFilteredRecipeIDs = nil
            Fire("TRADE_SKILL_LIST_UPDATE")
            Flush()
            assert(#lastView.rows == 1 and lastView.rows[1].recipe.id == 101)

            Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return prices[id] end } } }
            lastView.onProvider("auctionator")
            Flush()
            assert(lastView.provider.id == "auctionator")
            assert(CraftingPotentialSettings.priceProvider == "auctionator")
            Auctionator = nil
            lastView.onRefresh()
            Flush()
            assert(lastView.provider.id == "auctionpricelite")
            assert(CraftingPotentialSettings.priceProvider == "auctionator")

            lastView.onClose()
            assert(lastView == nil and toggleAnchor == ProfessionsFrame and toggleOpen == false)
            Fire("TRADE_SKILL_LIST_UPDATE")
            Flush()
            assert(lastView == nil and toggleClick)
            toggleClick()
            assert(lastView and toggleOpen)
            SlashCmdList.CRAFTINGPOTENTIAL()
            assert(lastView == nil and toggleAnchor == ProfessionsFrame and toggleOpen == false)
            Fire("TRADE_SKILL_LIST_UPDATE")
            visible = false
            page.hooks.OnHide()
            assert(lastView == nil and toggleAnchor == nil)
            OpenProfession()
            Flush()
            assert(lastView and toggleAnchor == ProfessionsFrame and toggleOpen)
            Fire("TRADE_SKILL_LIST_UPDATE")
            Fire("TRADE_SKILL_CLOSE")
            Flush()
            assert(lastView == nil and toggleAnchor == nil)
        ''')

    def test_writ_filter_uses_learned_output_ids_and_saved_preference(self):
        lua = LuaRuntime()
        lua.execute((ROOT / "tests/wow_mock.lua").read_text(encoding="utf-8"))
        lua.globals().cp = load_addon(lua, ADDON)
        lua.execute(r'''
            function cp.Render(view) lastView = view end
            function cp.RenderToggle() end
            local getSchematic = C_TradeSkillUI.GetRecipeSchematic
            local writOutputs = {[103] = 3848, [104] = 7969, [105] = 8069}
            function C_TradeSkillUI.GetRecipeSchematic(id, recraft, level)
                if writOutputs[id] then
                    return {outputItemID = writOutputs[id], quantityMin = 1, quantityMax = 1,
                        reagentSlotSchematics = {}}
                end
                return getSchematic(id, recraft, level)
            end

            CraftingPotentialSettings = {writsOnly = true}
            Fire("ADDON_LOADED", "CraftingPotential")
            OpenProfession()
            Flush()
            assert(lastView.writsOnly and #lastView.rows == 1)
            assert(lastView.rows[1].recipe.id == 103 and lastView.rows[1].recipe.outputID == 3848)
            assert(lastView.selected.recipe.id == 101)

            filteredIDs = {101, 102}
            Fire("TRADE_SKILL_LIST_UPDATE")
            Flush()
            assert(lastView.writsOnly and #lastView.rows == 0)
            lastView.onWritFilter(false)
            Flush()
            assert(not CraftingPotentialSettings.writsOnly and not lastView.writsOnly)
            assert(#lastView.rows == 2)
            lastView.onWritFilter(true)
            Flush()
            assert(CraftingPotentialSettings.writsOnly and #lastView.rows == 0)
        ''')

    @unittest.skipUnless((AUCTION / "tests/wow_mock.lua").is_file(), "needs sibling AuctionPriceLite checkout")
    def test_real_auctionpricelite_scan_cost_and_shortage(self):
        lua = LuaRuntime()
        lua.execute((AUCTION / "tests/wow_mock.lua").read_text(encoding="utf-8"))
        load_addon(lua, AUCTION / "AuctionPriceLite")
        lua.globals().cp = load_addon(lua, ADDON)
        lua.execute(r'''
            Fire("ADDON_LOADED", "AuctionPriceLite")
            EnterWorld()
            local provider = cp.GetProvider()
            local recipe = { id = 111, name = "Test", outputID = 2, minOutput = 2, maxOutput = 2,
                item = { quality = 2, classID = 4, level = 10, bindType = 2, equipLoc = "INVTYPE_CHEST" },
                reagents = { [1] = 3 } }

            assert(cp.Estimate(recipe, provider).cost == 297)
            rows = { {1, 2, 200}, {1, 2, 600}, {2, 1, 600} }
            SlashCmdList.AUCTIONPRICELITE("scan")
            Receive()
            Tick()

            local result = cp.Estimate(recipe, provider)
            assert(result.cost == 500 and result.sale == 640)
            recipe.reagents[1] = 5
            result = cp.Estimate(recipe, provider)
            assert(result.cost == nil and result.sale == nil and result.costReason)
        ''')

    def test_recipe_panel_and_sorting_controls(self):
        lua = LuaRuntime()
        namespace = lua.table()
        lua.execute(r'''
            local methods = {}
            local function Ignore() end
            local function Object(parent, template)
                local value = setmetatable({ children = {}, shown = true, scripts = {}, template = template },
                    { __index = methods })
                if parent then table.insert(parent.children, value) end
                return value
            end
            function CreateFrame(_, name, parent, template)
                assert(name == nil)
                return Object(parent, template)
            end
            function methods:CreateFontString() return Object(self) end
            function methods:CreateTexture() return Object() end
            function methods:SetFontString(font) self.font = font end
            function methods:GetFontString() return self.font end
            function methods:SetText(text) self.text = text end
            function methods:SetTextColor(...) self.color = {...} end
            function methods:SetColorTexture(...) self.color = {...} end
            function methods:SetScript(script, fn) self.scripts[script] = fn end
            function methods:SetSize(width, height) self.width, self.height = width, height end
            function methods:GetWidth() return self.width end
            function methods:SetPoint(_, relative, relativePoint, x, y)
                self.relative, self.relativePoint, self.x, self.y = relative, relativePoint, x, y
            end
            function methods:SetShown(shown) self.shown = shown end
            function methods:Show() self:SetShown(true) end
            function methods:Hide() self:SetShown(false) end
            function methods:SetScrollChild(child) self.scrollChild = child end
            for _, method in ipairs({
                "SetAllPoints", "ClearAllPoints", "SetWidth", "SetHeight", "SetFrameStrata",
                "SetClampedToScreen", "SetMovable", "EnableMouse", "RegisterForDrag", "StartMoving",
                "StopMovingOrSizing", "SetJustifyH", "SetJustifyV", "SetVerticalScroll", "SetWordWrap",
                "SetHighlightTexture",
            }) do methods[method] = Ignore end
            UIParent = Object()
            UIParent.width = 1800
            function UIParent:GetHeight() return 1000 end
            function FindText(frame, prefix)
                if frame.text and frame.text:sub(1, #prefix) == prefix then return frame end
                for _, child in ipairs(frame.children) do
                    local found = FindText(child, prefix)
                    if found then return found end
                end
            end
        ''')
        lua.execute((ADDON / "Window.lua").read_text(encoding="utf-8"), "CraftingPotential", namespace)
        lua.globals().cp = namespace
        lua.execute(r'''
            local a = {recipe = {id = 1, name = "Alpha"}, estimate = {cost = 900, sale = 50, disenchant = -175}}
            local b = {recipe = {id = 2, name = "Bravo"}, estimate = {cost = 400, sale = 400}}
            local c = {recipe = {id = 3, name = "Charlie"}, estimate = {}}
            local view = {
                anchor = {GetLeft = function() return 20 end, GetRight = function() return 800 end},
                selected = a, rows = {c, b, a},
                providers = {{id = "auctionpricelite", name = "AuctionPriceLite"}},
                provider = {id = "auctionpricelite", name = "AuctionPriceLite"},
                onProvider = function(id) providerSelected = id end,
                onAlt = function(alt) altSelected = alt end,
                onWritFilter = function(enabled) writsSelected = enabled end,
                onRefresh = function() refreshed = true end,
                onClose = function() cp.Render(nil) end,
            }
            cp.Render(view)
            local window = UIParent.children[1]
            assert(window.shown and FindText(window, "Auction profit"))
            local gain, loss = FindText(window, "+50c"), FindText(window, "-1s 75c")
            assert(gain.color[2] > gain.color[1] and loss.color[1] > loss.color[2])
            local list = FindText(window, "+  Recipes (3)")
            local header = FindText(window, "Sale profit")
            assert(not header.shown)
            list.scripts.OnClick()
            assert(header.shown)
            local child
            for _, frame in ipairs(window.children) do
                if frame.scrollChild then child = frame.scrollChild end
            end
            assert(child.children[2].children[1].text == "Alpha")
            header.scripts.OnClick()
            assert(child.children[2].children[1].text == "Bravo")
            assert(child.children[4].children[1].text == "Charlie")
            assert(header.text == "Sale profit v")
            header.scripts.OnClick()
            assert(child.children[2].children[1].text == "Alpha")
            assert(child.children[4].children[1].text == "Charlie")
            assert(#child.children == 4)
            view.rows = {}
            local writButton = FindText(window, "Writs only: off")
            writButton.scripts.OnClick()
            assert(writsSelected)
            view.writsOnly = true
            cp.Render(view)
            assert(child.children[1].shown and not child.children[2].shown)
            assert(FindText(window, "Writs only: on") and FindText(window, "No learned writ recipes"))
            local source = FindText(window, "Auto: ")
            local alt = FindText(window, "Enchanting alt")
            local refresh = FindText(window, "Refresh")
            assert(source.x + source.width < alt.x and alt.x + alt.width < refresh.x)
            assert(refresh.x + refresh.width < window.width)
            source.scripts.OnClick()
            alt.scripts.OnClick()
            refresh.scripts.OnClick()
            assert(providerSelected == "auctionpricelite" and altSelected and refreshed)
            cp.Render(nil)
            assert(not window.shown)
            local clicked = false
            function view.anchor:GetTop() return 900 end
            function view.anchor:GetBottom() return 100 end
            cp.RenderToggle(view.anchor, false, function() clicked = true end)
            local toggle = FindText(UIParent, "Show Crafting Profit")
            assert(toggle.shown and toggle.relative == view.anchor and toggle.relativePoint == "TOPLEFT")
            toggle.scripts.OnClick()
            assert(clicked)
            function view.anchor:GetTop() return 998 end
            cp.RenderToggle(view.anchor, true, function() end)
            assert(toggle.text == "Hide Crafting Profit" and toggle.relativePoint == "BOTTOMLEFT")
            cp.RenderToggle(nil)
            assert(not toggle.shown)
        ''')


if __name__ == "__main__":
    unittest.main()
