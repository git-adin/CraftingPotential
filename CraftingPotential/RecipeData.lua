-- SPDX-License-Identifier: GPL-3.0-or-later
local _, ns = ...

local requested = {}
local failed = {}

local function IsPositiveInteger(number)
    return type(number) == "number" and number > 0 and number < math.huge and number % 1 == 0
end

function ns.RequestItemData(id)
    if not requested[id] and not failed[id] and C_Item and C_Item.RequestLoadItemDataByID then
        requested[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
end

local function ReadItem(id)
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if not getInfo then return end
    local name, _, quality, level, _, _, _, _, equipLoc, _, _, classID, subclassID, bindType = getInfo(id)
    if name and quality and level and classID and bindType then
        return {quality = quality, level = level, classID = classID, subclassID = subclassID,
            bindType = bindType, equipLoc = equipLoc}
    end
    ns.RequestItemData(id)
end

function ns.ItemDataReceived(id, success)
    if not requested[id] then return false end
    requested[id] = nil
    if success == false then failed[id] = true end
    return true
end

function ns.RetryItemData()
    failed = {}
end

local function ReadReagents(slots)
    if type(slots) ~= "table" then return nil, "Recipe reagents are unavailable." end
    local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
    local materials = {}
    for _, slot in ipairs(slots) do
        if slot.required or (slot.required == nil and slot.reagentType == basic) then
            local choices = slot.reagents or {}
            if #choices ~= 1 then return nil, "Recipe requires a choice of reagents." end
            local reagent = choices[1]
            local id = reagent.itemID
            if not IsPositiveInteger(id) or reagent.currencyID then
                return nil, "Recipe requires a reagent without an auction item ID."
            end
            local count = slot.quantityRequired
            for _, quantity in ipairs(slot.variableQuantities or {}) do
                if quantity.reagent and quantity.reagent.itemID == id then count = quantity.quantity end
            end
            if not IsPositiveInteger(count) then return nil, "Recipe reagent quantity is unavailable." end
            materials[id] = (materials[id] or 0) + count
        end
    end
    return materials
end

local function Normalize(info, level, recraft)
    local recipe = {id = info.recipeID, name = info.name or ("Recipe " .. info.recipeID)}
    if info.learned == false then
        recipe.costReason = "Recipe is unlearned."
        return recipe
    end
    if recraft or info.isRecraft then
        recipe.costReason = "Recraft estimates are unavailable."
        return recipe
    end
    local schematic = C_TradeSkillUI.GetRecipeSchematic(recipe.id, false, level or info.unlockedRecipeLevel)
    if type(schematic) ~= "table" then
        recipe.costReason = "Recipe details are unavailable."
        return recipe
    end
    recipe.reagents, recipe.costReason = ReadReagents(schematic.reagentSlotSchematics)
    local itemType = Enum and Enum.TradeskillRecipeType and Enum.TradeskillRecipeType.Item or 1
    if not IsPositiveInteger(schematic.outputItemID)
        or (schematic.recipeType and schematic.recipeType ~= itemType) then
        return recipe
    end
    recipe.outputID = schematic.outputItemID
    recipe.minOutput, recipe.maxOutput = schematic.quantityMin, schematic.quantityMax
    recipe.item = ReadItem(recipe.outputID)
    return recipe
end

local function FilteredRecipeInfo(page, api)
    local found = {}
    local profession = page.professionInfo or (api.GetChildProfessionInfo and api.GetChildProfessionInfo())
    local skillLine = profession and profession.professionID
    local ids = api.GetFilteredRecipeIDs and api.GetFilteredRecipeIDs()
    if ids and api.GetRecipeInfo then
        for _, id in ipairs(ids) do
            if not skillLine or not api.IsRecipeInSkillLine or api.IsRecipeInSkillLine(id, skillLine) then
                local info = api.GetRecipeInfo(id)
                if info then found[#found + 1] = info end
            end
        end
        return found
    end

    local scroll = page.RecipeList and page.RecipeList.ScrollBox
    local tree = scroll and scroll:GetDataProvider()
    if tree and tree.EnumerateEntireRange then
        for _, node in tree:EnumerateEntireRange() do
            local info = node:GetData().recipeInfo
            if info then found[#found + 1] = info end
        end
    end
    return found
end

function ns.ReadRecipes(page)
    local api = C_TradeSkillUI
    local rows, selected = {}
    if not api or not api.GetRecipeSchematic or (api.IsTradeSkillReady and not api.IsTradeSkillReady()) then
        return rows
    end

    local form = page.SchematicForm
    local active = form and form.GetRecipeInfo and form:GetRecipeInfo()
    if active and IsPositiveInteger(active.recipeID) then
        local level = form.GetCurrentRecipeLevel and form:GetCurrentRecipeLevel()
        local transaction = form.GetTransaction and form:GetTransaction()
        local recraft = transaction and transaction.IsRecraft and transaction:IsRecraft()
        selected = Normalize(active, level, recraft)
    end

    local seen = {}
    for _, info in ipairs(FilteredRecipeInfo(page, api)) do
        if info.learned then
            local best = Professions and Professions.GetHighestLearnedRecipe
                and Professions.GetHighestLearnedRecipe(info) or info
            if IsPositiveInteger(best.recipeID) and not seen[best.recipeID] then
                seen[best.recipeID] = true
                local level = form and form.GetSelectedRecipeLevel and form:GetSelectedRecipeLevel(best.recipeID)
                rows[#rows + 1] = Normalize(best, level)
            end
        end
    end
    return rows, selected
end

function ns.KnowsDisenchant()
    local spellID, enchantingID = 13262, 333
    if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spellID) then
        return true
    end
    if IsPlayerSpell and IsPlayerSpell(spellID) then return true end
    if GetProfessions and GetProfessionInfo then
        local primary, secondary = GetProfessions()
        for _, index in pairs({primary, secondary}) do
            local _, _, rank, _, _, _, skillLine = GetProfessionInfo(index)
            if skillLine == enchantingID and type(rank) == "number" and rank > 0 then return true end
        end
    end
    return false
end
