-- SPDX-License-Identifier: GPL-3.0-or-later
local _, ns = ...

local providers = {}
local itemLinks = {}
local function Secret(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end

local function ValidPrice(value)
    return not Secret(value) and type(value) == "number" and value > 0 and value < math.huge
end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end

local function Register(provider)
    if type(provider) ~= "table" or type(provider.id) ~= "string" or provider.id == ""
        or type(provider.name) ~= "string" or type(provider.quote) ~= "function" then
        return false
    end
    for index, existing in ipairs(providers) do
        if existing.id == provider.id then providers[index] = provider; return true end
    end
    providers[#providers + 1] = provider
    return true
end

-- Third-party adapters implement quote(itemID, quantity) and return total copper,
-- optionally followed by known stock. Do not persist closures supplied by another addon.
function ns.RegisterPriceProvider(provider)
    if not Register(provider) then return false end
    if type(ns.QueueRefresh) == "function" then ns.QueueRefresh() end
    return true
end

CraftingPotential = CraftingPotential or {}
CraftingPotential.RegisterPriceProvider = ns.RegisterPriceProvider

local function Available(provider)
    if type(provider.available) ~= "function" then return true end
    return SafeCall(provider.available) == true
end

local function Builtin(provider)
    Register(provider)
end

Builtin({ id = "auctionpricelite", name = "AuctionPriceLite",
    available = function() return AuctionPriceLite and type(AuctionPriceLite.GetItemPrice) == "function" end,
    quote = function(itemID, quantity)
        if type(AuctionPriceLite.GetItemCost) == "function" then
            local total, found = SafeCall(AuctionPriceLite.GetItemCost, itemID, quantity)
            if total ~= nil or found ~= nil then return total, found end
        end
        local low = SafeCall(AuctionPriceLite.GetItemPrice, itemID)
        return ValidPrice(low) and low * quantity or nil
    end,
})

Builtin({ id = "auctionator", name = "Auctionator",
    available = function()
        local api = Auctionator and Auctionator.API and Auctionator.API.v1
        return api and type(api.GetAuctionPriceByItemID) == "function" or false
    end,
    quote = function(itemID, quantity)
        local api = Auctionator and Auctionator.API and Auctionator.API.v1
        local unit = SafeCall(api and api.GetAuctionPriceByItemID, "CraftingPotential", itemID)
        return ValidPrice(unit) and unit * quantity or nil
    end,
})

Builtin({ id = "tsm", name = "TradeSkillMaster",
    available = function() return TSM_API and type(TSM_API.GetCustomPriceValue) == "function" or false end,
    quote = function(itemID, quantity)
        local unit = SafeCall(TSM_API and TSM_API.GetCustomPriceValue, "DBMinBuyout", "i:" .. itemID)
        return ValidPrice(unit) and unit * quantity or nil
    end,
})

Builtin({ id = "auctioneer", name = "Auctioneer",
    available = function()
        return AucAdvanced and AucAdvanced.API and type(AucAdvanced.API.GetMarketValue) == "function"
            and C_Item and type(C_Item.GetItemInfo) == "function" or false
    end,
    quote = function(itemID, quantity)
        local link = itemLinks[itemID]
        if not link then
            local _, loadedLink = SafeCall(C_Item.GetItemInfo, itemID)
            if type(loadedLink) == "string" and not Secret(loadedLink) then
                itemLinks[itemID] = loadedLink
                link = loadedLink
            elseif type(ns.RequestItemData) == "function" then
                SafeCall(ns.RequestItemData, itemID)
            end
        end
        if not link then return nil end
        local unit = SafeCall(AucAdvanced.API.GetMarketValue, link)
        return ValidPrice(unit) and unit * quantity or nil
    end,
})

function ns.GetProviders()
    local available = {}
    for _, provider in ipairs(providers) do
        if Available(provider) then
            available[#available + 1] = { id = provider.id, name = provider.name }
        end
    end
    return available
end

function ns.GetProvider(preferredID)
    local first
    for _, provider in ipairs(providers) do
        if Available(provider) then
            if provider.id == preferredID then return provider end
            first = first or provider
        end
    end
    return first
end

function ns.QuotePrice(provider, itemID, quantity)
    if not provider or not Available(provider) or type(itemID) ~= "number" or itemID <= 0
        or type(quantity) ~= "number" or quantity <= 0 or quantity >= math.huge then
        return nil, nil, "Price unavailable."
    end
    local total, found = SafeCall(provider.quote, itemID, quantity)
    if found ~= nil and (Secret(found) or type(found) ~= "number" or found < quantity) then
        return nil, found, "Insufficient auction stock."
    end
    if not ValidPrice(total) then return nil, found, "A valid price is unavailable." end
    return total, found
end
