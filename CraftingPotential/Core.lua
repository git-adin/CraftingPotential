-- SPDX-License-Identifier: GPL-3.0-or-later
local addonName, ns = ...
local events = CreateFrame("Frame")
local queued, hidden, pageHooked
local settings, Refresh

local function SetProvider(id)
    settings.priceProvider = id
    ns.QueueRefresh()
end

local function SetAlt(enabled)
    settings.enchantingAlt = enabled == true
    ns.QueueRefresh()
end

local function SetWritFilter(enabled)
    settings.writsOnly = enabled == true
    ns.QueueRefresh()
end

local function RefreshPrices()
    ns.RetryItemData()
    ns.QueueRefresh()
end

local function Close()
    hidden = true
    Refresh()
end

local function Toggle()
    hidden = not hidden
    Refresh()
end

local function HideProfession()
    queued, hidden = nil, nil
    ns.Render(nil)
    ns.RenderToggle(nil)
end

Refresh = function()
    local frame = ProfessionsFrame
    local page = frame and frame.CraftingPage
    if not page or not page:IsVisible()
        or (Professions and Professions.InLocalCraftingMode and not Professions.InLocalCraftingMode()) then
        HideProfession()
        return
    end
    ns.RenderToggle(frame, not hidden, Toggle)
    if hidden then
        ns.Render(nil)
        return
    end
    local recipes, selected = ns.ReadRecipes(page)
    local provider = ns.GetProvider(settings.priceProvider)
    local mode = ns.KnowsDisenchant() and "character" or (settings.enchantingAlt and "alt" or nil)

    local function Record(recipe)
        return {recipe = recipe, estimate = ns.Estimate(recipe, provider, mode)}
    end

    local rows = {}
    for _, recipe in ipairs(recipes) do
        if not settings.writsOnly or ns.writItems[recipe.outputID] then
            rows[#rows + 1] = Record(recipe)
        end
    end
    ns.Render({
        anchor = frame,
        selected = selected and Record(selected),
        rows = rows,
        providers = ns.GetProviders(),
        provider = provider,
        preferredID = settings.priceProvider,
        alt = settings.enchantingAlt,
        writsOnly = settings.writsOnly,
        disenchantMode = mode,
        onProvider = SetProvider,
        onAlt = SetAlt,
        onWritFilter = SetWritFilter,
        onRefresh = RefreshPrices,
        onClose = Close,
    })
end

function ns.QueueRefresh()
    if not settings or queued then return end
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    if not page or not page:IsVisible() then return end
    local token = {}
    queued = token
    C_Timer.After(0.08, function()
        if queued ~= token then return end
        queued = nil
        Refresh()
    end)
end

local function WatchCraftingPage()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    if not page or pageHooked == page then return end
    pageHooked = page
    page:HookScript("OnShow", ns.QueueRefresh)
    page:HookScript("OnHide", HideProfession)
end

local function Initialize()
    if type(CraftingPotentialSettings) ~= "table" then CraftingPotentialSettings = {} end
    settings = CraftingPotentialSettings
    if type(settings.priceProvider) ~= "string" then settings.priceProvider = nil end
    settings.enchantingAlt = settings.enchantingAlt == true
    settings.writsOnly = settings.writsOnly == true

    SLASH_CRAFTINGPOTENTIAL1 = "/craftingpotential"
    SlashCmdList.CRAFTINGPOTENTIAL = function()
        local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
        if not page or not page:IsVisible() then
            print("CraftingPotential: open a crafting profession to see estimates.")
            return
        end
        Toggle()
    end

    for _, event in ipairs({
        "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE",
        "TRADE_SKILL_DETAILS_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "NEW_RECIPE_LEARNED",
        "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT", "SPELLS_CHANGED", "SKILL_LINES_CHANGED",
    }) do
        events:RegisterEvent(event)
    end
    for _, signal in ipairs({
        "ProfessionsRecipeListMixin.Event.OnRecipeSelected",
        "Professions.RecipeSelected",
        "Professions.ProfessionSelected",
        "ProfessionsFrame.Minimized",
        "AuctionPriceLite.PricesChanged",
    }) do
        EventRegistry:RegisterCallback(signal, ns.QueueRefresh, events)
    end
    WatchCraftingPage()
    ns.QueueRefresh()
end

events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, argument, success)
    if event == "ADDON_LOADED" then
        if argument == addonName then
            Initialize()
        elseif settings then
            WatchCraftingPage()
            ns.QueueRefresh()
        end
    elseif event == "TRADE_SKILL_CLOSE" then
        HideProfession()
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
        if ns.ItemDataReceived(argument, success) then ns.QueueRefresh() end
    else
        WatchCraftingPage()
        ns.QueueRefresh()
    end
end)
