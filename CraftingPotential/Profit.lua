-- SPDX-License-Identifier: GPL-3.0-or-later
local _, ns = ...

local function Secret(value)
    return type(issecretvalue) == "function" and issecretvalue(value)
end

local function FinitePositive(value)
    return not Secret(value) and type(value) == "number" and value > 0 and value < math.huge
end

local function RecipeOutputQuantity(recipe)
    local minimum = recipe.minOutput
    local maximum = recipe.maxOutput or minimum
    if not FinitePositive(minimum) or not FinitePositive(maximum) or maximum < minimum then return nil end
    return (minimum + maximum) / 2
end

local function MaterialCost(recipe, provider)
    if recipe.costReason then return nil, recipe.costReason end
    if type(recipe.reagents) ~= "table" then return nil, "Required reagent data is unavailable." end
    local total = 0
    for itemID, quantity in pairs(recipe.reagents) do
        if type(itemID) ~= "number" or itemID <= 0 or not FinitePositive(quantity) then
            return nil, "A required reagent has invalid item or quantity data."
        end
        local price, _, reason = ns.QuotePrice(provider, itemID, quantity)
        if not price then return nil, "Reagent price unavailable: " .. (reason or "unknown item") end
        total = total + price
    end
    return total
end

local function SaleProfit(recipe, provider, cost)
    if not cost then return nil, "Material cost is unavailable." end
    if not FinitePositive(recipe.outputID) then return nil, "Recipe output is not a marketable item." end
    if not recipe.item then return nil, "Waiting for output item data." end
    if ns.IsBoundOutput(recipe.item) then return nil, "Bound outputs cannot be sold on the auction house." end
    local quantity = RecipeOutputQuantity(recipe)
    if not quantity then return nil, "Recipe output quantity is invalid." end
    local unit, _, reason = ns.QuotePrice(provider, recipe.outputID, 1)
    if not unit then return nil, "Output price unavailable: " .. (reason or "price unavailable") end
    return unit * quantity * 0.95 - cost
end

local function DisenchantProfit(recipe, provider, mode, cost)
    if mode ~= "character" and mode ~= "alt" then return nil, "Enchanting comparison is disabled." end
    if not cost then return nil, "Material cost is unavailable." end
    if not FinitePositive(recipe.outputID) then return nil, "Recipe output is not an item." end
    if not recipe.item then return nil, "Waiting for output item data." end
    local value, reason = ns.ExpectedDisenchantValue(recipe.item, provider, mode, recipe.outputID)
    if not value then return nil, reason end
    local quantity = RecipeOutputQuantity(recipe)
    if not quantity then return nil, "Recipe output quantity is invalid." end
    return value * quantity - cost, reason
end

function ns.Estimate(recipe, provider, disenchantMode)
    recipe = type(recipe) == "table" and recipe or {}
    local result = { cost = nil, sale = nil, disenchant = nil }
    local cost, costReason = MaterialCost(recipe, provider)
    result.cost = cost
    result.costReason = costReason
    result.sale, result.saleReason = SaleProfit(recipe, provider, cost)
    result.disenchant, result.disenchantReason = DisenchantProfit(recipe, provider, disenchantMode, cost)
    return result
end
