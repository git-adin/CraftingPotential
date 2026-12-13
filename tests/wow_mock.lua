local events = {}
local callbacks = {}
local timers = {}

function CreateFrame()
    local frame = {}
    function frame:RegisterEvent(event) events[event] = true end
    function frame:SetScript(_, callback) self.callback = callback end
    eventFrame = frame
    return frame
end

function Fire(event, ...)
    if events[event] then eventFrame:callback(event, ...) end
end

EventRegistry = {}
function EventRegistry:RegisterCallback(event, callback, owner)
    callbacks[event] = function(...) callback(owner, ...) end
end
function EventRegistry:TriggerEvent(event, ...)
    if callbacks[event] then callbacks[event](...) end
end

C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
function Flush()
    local pending = timers
    timers = {}
    for _, callback in ipairs(pending) do callback() end
end

SlashCmdList = {}
function print(message) lastMessage = message end
C_SpellBook = { IsSpellKnown = function(id) return id == 13262 and knowsDisenchant end }

requestCount = {}
C_Item = {
    GetItemInfo = function(id)
        if id == 100 and not itemReady then return end
        return "Test Item", "item:" .. id, 2, 10, nil, nil, nil, 1, "INVTYPE_CHEST", nil, nil, 4, 1, 2
    end,
    RequestLoadItemDataByID = function(id) requestCount[id] = (requestCount[id] or 0) + 1 end,
}
prices = setmetatable({ [1] = 100, [100] = 400 }, { __index = function() return 1000 end })

local function Slot(id, count, required)
    return { required = required, reagentType = required and 1 or 2, quantityRequired = count,
        reagents = { { itemID = id } } }
end
local infos = {
    [101] = { recipeID = 101, name = "Test Robe", learned = true },
    [102] = { recipeID = 102, name = "Enchant Gloves", learned = true },
    [103] = { recipeID = 103, name = "Choice Test", learned = true },
    [104] = { recipeID = 104, name = "Unlearned", learned = false },
    [105] = { recipeID = 105, name = "Other profession", learned = true },
}
local schematics = {
    [101] = { outputItemID = 100, quantityMin = 2, quantityMax = 4,
        reagentSlotSchematics = { Slot(1, 1, true), Slot(1, 2, true), Slot(6, 20, false) } },
    [102] = { recipeType = 3, reagentSlotSchematics = { Slot(1, 1, true) } },
    [103] = { outputItemID = 100, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = {
        { required = true, quantityRequired = 1, reagents = { {itemID = 1}, {itemID = 5} } },
    } },
}

filteredIDs = {101, 102, 103, 104, 105, 101}
selectedID = 101
C_TradeSkillUI = {
    GetRecipeInfo = function(id) return infos[id] end,
    GetRecipeSchematic = function(id, recraft, level)
        assert(not recraft)
        assert(level == nil or level == 2)
        return schematics[id]
    end,
    GetFilteredRecipeIDs = function() return filteredIDs end,
    IsRecipeInSkillLine = function(id, skillLine) return id ~= 105 and skillLine == 197 end,
}

page = {
    hooks = {},
    professionInfo = { professionID = 197 },
    SchematicForm = {
        GetRecipeInfo = function() return infos[selectedID] end,
        GetCurrentRecipeLevel = function() return 2 end,
    },
}
function page:IsVisible() return visible end
function page:HookScript(script, callback) self.hooks[script] = callback end
function OpenProfession()
    ProfessionsFrame = { CraftingPage = page }
    visible = true
    Fire("ADDON_LOADED", "Blizzard_Professions")
    Fire("TRADE_SKILL_SHOW")
    page.hooks.OnShow()
end
