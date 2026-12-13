-- SPDX-License-Identifier: GPL-3.0-or-later
local _, ns = ...

local excludedWands = {
    [11287] = true, -- Lesser Magic Wand
    [11288] = true, -- Greater Magic Wand
    [11289] = true, -- Lesser Mystic Wand
    [11290] = true, -- Greater Mystic Wand
    [217287] = true, -- Greater Mystic Wand (Forever)
    [247789] = true, -- Novice's Practice Wand
}

-- Outcomes below are item ID, probability, and midpoint quantity. Forever band splits
-- and observed odds are from the cited sources in SOURCES.md; rare below ilvl 21
-- and epic weapon Nexus Crystal rows are inferred estimates.
local bands = {
    uncommon = {
        armor = {
            {5,15, {{10940,.80,1.5},{10938,.20,1.5}}},
            {16,20, {{10940,.75,2.5},{10939,.20,1.5},{10978,.05,1}}},
            {21,25, {{10940,.75,5},{10998,.15,1.5},{10978,.10,1}}},
            {26,30, {{11083,.75,1.5},{11082,.20,1.5},{11084,.05,1}}},
            {31,35, {{11083,.75,3.5},{11134,.20,1.5},{11138,.05,1}}},
            {36,40, {{11137,.75,1.5},{11135,.20,1.5},{11139,.05,1}}},
            {41,45, {{11137,.75,3.5},{11174,.20,1.5},{11177,.05,1}}},
            {46,50, {{11176,.75,1.5},{11175,.20,1.5},{11178,.05,1}}},
            {51,55, {{11176,.75,3.5},{16202,.22,1.5},{14343,.03,1}}},
            {56,60, {{16204,.75,1.5},{16203,.22,1.5},{14344,.03,1}}},
            {61,99, {{16204,.75,3.5},{16203,.22,2.5},{14344,.03,1}}},
        },
        weapon = {
            {5,15, {{10940,.20,1.5},{10938,.80,1.5}}},
            {16,20, {{10940,.20,2.5},{10939,.75,1.5},{10978,.05,1}}},
            {21,25, {{10940,.15,5},{10939,.75,1.5},{10978,.10,1}}},
            {26,30, {{11083,.20,1.5},{10939,.75,1.5},{11084,.05,1}}},
            {31,35, {{11083,.20,3.5},{11134,.75,1.5},{11138,.05,1}}},
            {36,40, {{11137,.20,1.5},{11135,.75,1.5},{11139,.05,1}}},
            {41,45, {{11137,.20,3.5},{11174,.75,1.5},{11177,.05,1}}},
            {46,50, {{11176,.20,1.5},{11175,.75,1.5},{11178,.05,1}}},
            {51,55, {{11176,.22,3.5},{16202,.75,1.5},{14343,.03,1}}},
            {56,60, {{16204,.22,1.5},{16203,.75,1.5},{14344,.03,1}}},
            {61,99, {{16204,.22,3.5},{16203,.75,2.5},{14344,.03,1}}},
        },
    },
    rare = {
        armor = {
            {5,15, {{10940,.80,2.5},{10938,.20,2.5}}, true},
            {16,20, {{10940,.75,3.5},{10939,.20,2.5},{10978,.05,1}}},
            {21,25, {{10978,1,1}}}, {26,30, {{11084,1,1}}},
            {31,35, {{11138,1,1}}}, {36,40, {{11139,1,1}}},
            {41,45, {{11177,1,1}}}, {46,50, {{11178,1,1}}},
            {51,55, {{14343,1,1}}}, {56,99, {{14344,1,1}}},
        },
        weapon = {
            {5,15, {{10938,.80,2.5},{10940,.20,2.5}}, true},
            {16,20, {{10939,.75,2.5},{10940,.20,3.5},{10978,.05,1}}, true},
            {21,25, {{10978,1,1}}}, {26,30, {{11084,1,1}}},
            {31,35, {{11138,1,1}}}, {36,40, {{11139,1,1}}},
            {41,45, {{11177,1,1}}}, {46,50, {{11178,1,1}}},
            {51,55, {{14343,1,1}}}, {56,99, {{14344,1,1}}},
        },
    },
    epic = {
        armor = {
            {40,45, {{11177,1,3}}}, {46,50, {{11178,1,3}}},
            {51,55, {{14343,1,3}}}, {56,99, {{20725,1,1}}},
        },
        weapon = {
            {40,45, {{11177,1,3}}}, {46,50, {{11178,1,3}}},
            {51,55, {{14343,1,3}}}, {56,99, {{20725,1,1}}, true},
        },
    },
}

local function Secret(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end

local function Type(item)
    if Secret(item.classID) or Secret(item.subclassID) or Secret(item.equipLoc) then return nil end
    local weaponLocations = {
        INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true,
        INVTYPE_WEAPONOFFHAND = true, INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true,
        INVTYPE_THROWN = true,
    }
    if item.classID == 2 then
        -- Fishing poles use the weapon class but do not produce enchanting mats.
        if item.subclassID == 20 or not weaponLocations[item.equipLoc] then return nil end
        return "weapon"
    end
    if item.classID == 4 then
        local armorLocations = {
            INVTYPE_HEAD = true, INVTYPE_NECK = true, INVTYPE_SHOULDER = true, INVTYPE_BODY = true,
            INVTYPE_CHEST = true, INVTYPE_WAIST = true, INVTYPE_LEGS = true, INVTYPE_FEET = true,
            INVTYPE_WRIST = true, INVTYPE_HAND = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true,
            INVTYPE_CLOAK = true, INVTYPE_ROBE = true, INVTYPE_TABARD = true,
            INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true,
        }
        if not armorLocations[item.equipLoc] then return nil end
        -- Shields are armor-class items, but require the weapon outcome table.
        if item.equipLoc == "INVTYPE_SHIELD" or item.equipLoc == "INVTYPE_HOLDABLE" then return "weapon" end
        return "armor"
    end
end

local function Outcomes(item)
    if type(item) ~= "table" or Secret(item.quality) or Secret(item.level)
        or type(item.quality) ~= "number" or type(item.level) ~= "number" then return nil end
    local category = ({ [2] = "uncommon", [3] = "rare", [4] = "epic" })[item.quality]
    local kind = Type(item)
    if not category or not kind then return nil end
    for _, band in ipairs(bands[category][kind]) do
        if item.level >= band[1] and item.level <= band[2] then return band[3], band[4] end
    end
end

local function Bound(item)
    -- WoW bindType values include pickup (1), quest (4), and account-bound
    -- variants (5-8 in clients that expose account-bound item types).
    if Secret(item.bindType) then return true end
    return item.bindType == 1 or item.bindType == 4 or item.bindType == 5
        or item.bindType == 6 or item.bindType == 7 or item.bindType == 8
end

function ns.ExpectedDisenchantValue(item, provider, mode, itemID)
    if mode ~= "character" and mode ~= "alt" then return nil, "Enchanting comparison is disabled." end
    if type(item) ~= "table" then return nil, "Waiting for item data." end
    if excludedWands[itemID] then return nil, "This crafted wand cannot be disenchanted." end
    if mode == "alt" and Bound(item) then return nil, "The Enchanting alt cannot receive this bound item." end
    local outcomes, inferred = Outcomes(item)
    if not outcomes then return nil, "No modeled disenchant outcome for this item." end
    local expected = 0
    for _, outcome in ipairs(outcomes) do
        local unit, _, reason = ns.QuotePrice(provider, outcome[1], 1)
        if not unit then return nil, "Unpriced disenchant material: " .. (reason or "price unavailable") end
        expected = expected + outcome[2] * outcome[3] * unit
    end
    return expected * 0.95, inferred and "Estimated disenchant odds; some outcomes are inferred." or "Estimated disenchant odds."
end

function ns.IsBoundOutput(item)
    return type(item) == "table" and Bound(item)
end
