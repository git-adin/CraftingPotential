-- SPDX-License-Identifier: GPL-3.0-or-later
local _, ns = ...

local WIDTH, COLLAPSED, EXPANDED = 448, 264, 512
local ROW_WIDTH, ROW_HEIGHT = 408, 24
local TEXT = {0.91, 0.93, 0.96}
local MUTED = {0.66, 0.72, 0.79}
local GOLD = {0.97, 0.79, 0.44}
local PROFIT = {0.52, 0.87, 0.64}
local LOSS = {1, 0.59, 0.54}

local window, listChild, view, anchor, empty
local rows, headers = {}, {}
local sortKey, sortAscending = "name", true
local providerButton, altButton, listButton, writButton, toggleButton, toggleCallback
local columns = {
    {key = "name", title = "Recipe", x = 0, width = 156, justify = "LEFT"},
    {key = "cost", title = "Cost", x = 156, width = 80, justify = "RIGHT"},
    {key = "sale", title = "Sale profit", x = 236, width = 84, justify = "RIGHT"},
    {key = "disenchant", title = "DE profit", x = 320, width = 88, justify = "RIGHT"},
}

local function setMoney(region, value, signed, placeholder)
    if not value or value ~= value or math.abs(value) == math.huge then
        region:SetText(placeholder or "-")
        region:SetTextColor(unpack(MUTED))
        return
    end
    local amount = math.floor(math.abs(value) + 0.5)
    local sign, color = "", TEXT
    if signed and amount > 0 then
        if value < 0 then sign, color = "-", LOSS else sign, color = "+", PROFIT end
    end
    local gold = math.floor(amount / 10000)
    local silver, copper = math.floor(amount / 100) % 100, amount % 100
    local money
    if gold > 0 then
        money = string.format("%.0fg %02ds %02dc", gold, silver, copper)
    elseif silver > 0 then
        money = string.format("%ds %02dc", silver, copper)
    else
        money = string.format("%dc", copper)
    end
    region:SetText(sign .. money)
    region:SetTextColor(unpack(color))
end

local function fill(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetAllPoints(parent)
    texture:SetColorTexture(r, g, b, a or 1)
    return texture
end

local function createText(parent, template, x, y, width, height, justify, color)
    local text = parent:CreateFontString(nil, "OVERLAY", template)
    text:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    text:SetSize(width, height)
    text:SetJustifyH(justify or "LEFT")
    text:SetJustifyV("MIDDLE")
    text:SetTextColor(unpack(color or TEXT))
    return text
end

local function makeButton(parent, text, x, y, width, height, callback)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    fill(button, "BACKGROUND", 0.13, 0.17, 0.23)
    button:SetHighlightTexture(fill(button, "HIGHLIGHT", 0.76, 0.83, 0.95, 0.14))
    local label = createText(button, "GameFontHighlightSmall", 5, 0, width - 10, height, "CENTER")
    label:SetWordWrap(false)
    button:SetFontString(label)
    button:SetText(text)
    button:SetScript("OnClick", callback)
    return button
end

function ns.RenderToggle(profession, panelOpen, onClick)
    toggleCallback = onClick
    if not profession then
        if toggleButton then toggleButton:Hide() end
        return
    end
    local width, height, gap = 144, 24, 6
    if not toggleButton then
        toggleButton = makeButton(UIParent, "", 0, 0, width, height, function()
            if toggleCallback then toggleCallback() end
        end)
        toggleButton:SetFrameStrata("DIALOG")
        toggleButton:SetClampedToScreen(true)
    end

    local top, bottom = profession:GetTop(), profession:GetBottom()
    local left = profession:GetLeft()
    toggleButton:ClearAllPoints()
    if top and UIParent:GetHeight() - top >= height + gap then
        toggleButton:SetPoint("BOTTOMLEFT", profession, "TOPLEFT", 0, gap)
    elseif bottom and bottom >= height + gap then
        toggleButton:SetPoint("TOPLEFT", profession, "BOTTOMLEFT", 0, -gap)
    elseif left and left >= width + gap then
        toggleButton:SetPoint("TOPRIGHT", profession, "TOPLEFT", -gap, 0)
    else
        toggleButton:SetPoint("TOPLEFT", UIParent, "TOPLEFT", gap, -gap)
    end
    toggleButton:SetText(panelOpen and "Hide Crafting Profit" or "Show Crafting Profit")
    toggleButton:Show()
end

local function sortValue(record, key)
    if key == "name" then return record.recipe.name end
    return record.estimate[key]
end

local function sortedRecords(records)
    local result = {}
    for i, record in ipairs(records) do result[i] = record end
    table.sort(result, function(a, b)
        local av, bv = sortValue(a, sortKey), sortValue(b, sortKey)
        if av == bv then
            if a.recipe.name ~= b.recipe.name then return a.recipe.name < b.recipe.name end
            return a.recipe.id < b.recipe.id
        end
        if av == nil then return false end
        if bv == nil then return true end
        if sortAscending then return av < bv end
        return av > bv
    end)
    return result
end

local function setSort(key)
    if sortKey == key then
        sortAscending = not sortAscending
    else
        sortKey, sortAscending = key, key == "name" or key == "cost"
    end
    window.scroll:SetVerticalScroll(0)
    ns.Render(view)
end

local function cycleProvider()
    local index = 0
    if view.preferredID then
        index = #view.providers
        for i, provider in ipairs(view.providers) do
            if provider.id == view.preferredID then
                index = i
                break
            end
        end
    end
    local nextProvider = view.providers[index + 1]
    view.onProvider(nextProvider and nextProvider.id)
end

local function ensureWindow()
    if window then return end
    window = CreateFrame("Frame", nil, UIParent)
    window:SetSize(WIDTH, EXPANDED)
    window:SetFrameStrata("DIALOG")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    fill(window, "BACKGROUND", 0.055, 0.073, 0.10)
    local accent = window:CreateTexture(nil, "BORDER")
    accent:SetPoint("TOPLEFT")
    accent:SetPoint("TOPRIGHT")
    accent:SetHeight(2)
    accent:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)

    createText(window, "GameFontHighlightLarge", 14, -10, 380, 26):SetText("Crafting Potential")
    makeButton(window, "X", 410, -10, 24, 24, function() view.onClose() end)
    providerButton = makeButton(window, "", 14, -45, 176, 26, cycleProvider)
    altButton = makeButton(window, "", 198, -45, 156, 26, function() view.onAlt(not view.alt) end)
    makeButton(window, "Refresh", 362, -45, 72, 26, function() view.onRefresh() end)

    local selected = CreateFrame("Frame", nil, window)
    selected:SetPoint("TOPLEFT", window, "TOPLEFT", 14, -81)
    selected:SetSize(420, 141)
    fill(selected, "BACKGROUND", 0.088, 0.115, 0.157)
    selected.name = createText(selected, "GameFontHighlight", 12, -6, 396, 24, nil, GOLD)
    selected.name:SetWordWrap(false)

    for index, metric in ipairs({
        {key = "cost", title = "Material cost"},
        {key = "sale", title = "Auction profit"},
        {key = "disenchant", title = "Disenchant profit"},
    }) do
        local y = -29 - (index - 1) * 22
        createText(selected, "GameFontHighlightSmall", 12, y, 236, 22, nil, MUTED):SetText(metric.title)
        selected[metric.key] = createText(selected, "GameFontHighlight", 248, y, 160, 22, "RIGHT")
    end
    selected.note = createText(selected, "GameFontHighlightSmall", 12, -96, 396, 38, nil, MUTED)
    window.selected = selected
    listButton = makeButton(window, "", 14, -233, 150, 23, function()
        window.listOpen = not window.listOpen
        ns.Render(view)
    end)
    writButton = makeButton(window, "", 174, -233, 140, 23, function()
        window.listOpen = true
        window.scroll:SetVerticalScroll(0)
        view.onWritFilter(not view.writsOnly)
    end)
    createText(window, "GameFontHighlightSmall", 324, -233, 110, 23, "RIGHT", MUTED)
        :SetText("5% auction cut")

    for _, column in ipairs(columns) do
        local key = column.key
        local button = makeButton(window, column.title, 14 + column.x, -268, column.width - 2, 22,
            function() setSort(key) end)
        button:GetFontString():SetJustifyH(column.justify)
        headers[#headers + 1] = {button = button, title = column.title, key = key}
    end

    local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", window, "TOPLEFT", 14, -295)
    scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -26, 12)
    listChild = CreateFrame("Frame", nil, scroll)
    listChild:SetWidth(ROW_WIDTH)
    listChild:SetHeight(1)
    scroll:SetScrollChild(listChild)
    empty = createText(listChild, "GameFontHighlightSmall", 6, 0, ROW_WIDTH - 12, 30, nil, MUTED)
    window.scroll = scroll
    window:Hide()
end

local function updateDetails()
    local record, panel = view.selected, window.selected
    local estimate = record and record.estimate or {}
    panel.name:SetText(record and record.recipe.name or "Select a recipe")
    setMoney(panel.cost, estimate.cost, false, "Unavailable")
    setMoney(panel.sale, estimate.sale, true, "Unavailable")
    setMoney(panel.disenchant, estimate.disenchant, true, "Unavailable")
    local notes = {}
    if record then
        if estimate.cost == nil and estimate.costReason then
            notes[1] = estimate.costReason
        else
            if estimate.sale == nil and estimate.saleReason then notes[#notes + 1] = "Sale: " .. estimate.saleReason end
            if view.disenchantMode and estimate.disenchantReason then
                local prefix = view.disenchantMode == "alt" and "Alt: " or "Disenchant: "
                notes[#notes + 1] = prefix .. estimate.disenchantReason
            elseif not view.disenchantMode then
                notes[#notes + 1] = "Disenchant estimates require Enchanting or the alt setting."
            end
        end
    end
    panel.note:SetText(table.concat(notes, "\n"))
end

local function updateRows()
    local records = sortedRecords(view.rows)
    empty:SetText(view.writsOnly and "No learned writ recipes match the current profession filters."
        or "No learned recipes match the current profession filters.")
    empty:SetShown(#records == 0)
    for index, record in ipairs(records) do
        local row = rows[index]
        if not row then
            row = CreateFrame("Frame", nil, listChild)
            row:SetPoint("TOPLEFT", listChild, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
            row:SetSize(ROW_WIDTH, ROW_HEIGHT)
            row.background = fill(row, "BACKGROUND", 0.088, 0.115, 0.157)
            row.cells = {}
            for _, column in ipairs(columns) do
                local cell = createText(row, "GameFontHighlightSmall", column.x + 5, 0,
                    column.width - 12, ROW_HEIGHT, column.justify)
                cell:SetWordWrap(false)
                row.cells[column.key] = cell
            end
            rows[index] = row
        end
        local selection = view.selected and view.selected.recipe.id == record.recipe.id
        if selection then
            row.background:SetColorTexture(0.17, 0.21, 0.27)
        elseif index % 2 == 0 then
            row.background:SetColorTexture(0.085, 0.112, 0.15)
        else
            row.background:SetColorTexture(0.065, 0.091, 0.125)
        end
        row.cells.name:SetText(record.recipe.name)
        row.cells.name:SetTextColor(unpack(selection and GOLD or TEXT))
        setMoney(row.cells.cost, record.estimate.cost, false)
        setMoney(row.cells.sale, record.estimate.sale, true)
        setMoney(row.cells.disenchant, record.estimate.disenchant, true)
        row:Show()
    end
    for index = #records + 1, #rows do rows[index]:Hide() end
    listChild:SetHeight(math.max(ROW_HEIGHT, #records * ROW_HEIGHT))
end

function ns.Render(nextView)
    view = nextView
    if not view then
        if window then window:Hide() end
        return
    end
    ensureWindow()
    if anchor ~= view.anchor then
        anchor = view.anchor
        window:ClearAllPoints()
        local right, left = anchor:GetRight(), anchor:GetLeft()
        local width = WIDTH + 8
        if right and UIParent:GetWidth() - right >= width then
            window:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0)
        elseif left and left >= width then
            window:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -8, 0)
        else
            window:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -8)
        end
    end

    local providerName = view.provider and view.provider.name or "No prices"
    local selectedProvider = view.provider and view.preferredID == view.provider.id
    providerButton:SetText((view.provider and not selectedProvider and "Auto: " or "") .. providerName)
    altButton:SetText(view.alt and "Enchanting alt: on" or "Enchanting alt: off")
    altButton:GetFontString():SetTextColor(unpack(view.alt and PROFIT or MUTED))
    updateDetails()

    local open = window.listOpen == true
    listButton:SetText((open and "-  " or "+  ") .. "Recipes (" .. #view.rows .. ")")
    writButton:SetText(view.writsOnly and "Writs only: on" or "Writs only: off")
    writButton:GetFontString():SetTextColor(unpack(view.writsOnly and GOLD or MUTED))
    for _, header in ipairs(headers) do
        local active = header.key == sortKey
        header.button:SetShown(open)
        header.button:SetText(header.title .. (active and (sortAscending and " ^" or " v") or ""))
        header.button:GetFontString():SetTextColor(unpack(active and GOLD or TEXT))
    end
    window:SetHeight(open and EXPANDED or COLLAPSED)
    window.scroll:SetShown(open)
    if open then updateRows() end
    window:Show()
end
