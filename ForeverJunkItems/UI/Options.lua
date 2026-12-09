-- Options window (/fji). Flat dark style (UI/Style.lua), no templates:
-- a status card with the main switch, the looting settings, the two item
-- lists side by side and the professions in the footer.
local _, ns = ...

local UI = {}
ns.UI = UI

-- Grey value steps, in copper.
UI.GREY_STEPS = { 0, 100, 200, 500, 1000, 2000, 5000, 10000, 20000, 50000 }
UI.RESERVE_MIN, UI.RESERVE_MAX = 0, 16
UI.LIST_ROWS = 5

local WIDTH, HEIGHT = 520, 700
local HEADER, FOOTER, MARGIN = 50, 40, 18
local LIST_ROW_HEIGHT = 22
local frame
local refreshers = {}

local function tooltip(widget, title, text)
    widget:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0)
        if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

-- Frames that take the mouse (for tooltips) still move the window.
local function dragsWindow(widget)
    widget:EnableMouse(true)
    widget:RegisterForDrag("LeftButton")
    widget:SetScript("OnDragStart", function() frame:StartMoving() end)
    widget:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
end

function UI.StepGrey(current, direction)
    local steps, index = UI.GREY_STEPS, 1
    for i, v in ipairs(steps) do
        if v <= current then index = i end
    end
    index = math.max(1, math.min(#steps, index + direction))
    return steps[index]
end

local function itemLabel(id)
    local name, _, quality = nil, nil, nil
    if GetItemInfo then name, _, quality = GetItemInfo(id) end
    if not name then return "Item " .. id end
    local color = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    return color and color.hex and (color.hex .. name .. "|r") or name
end

local function itemIcon(id)
    if GetItemInfoInstant then
        local icon = select(5, GetItemInfoInstant(id))
        if icon then return icon end
    end
    return GetItemIcon and GetItemIcon(id) or nil
end

-- Sorted item IDs of a list.
function UI.Sorted(list)
    local ids = {}
    for id in pairs(list) do ids[#ids + 1] = id end
    table.sort(ids)
    return ids
end

-- Section title above a card ("LOOTING").
local function heading(parent, title, y)
    local s = ns.Style.Label(parent, 11, ns.Style.PALETTE.muted)
    s:SetPoint("TOPLEFT", MARGIN + 2, y)
    s:SetText(string.upper(title))
    return y - 18
end

local function card(parent, x, y, width, height)
    local c = CreateFrame("Frame", nil, parent)
    c:SetPoint("TOPLEFT", x, y)
    c:SetSize(width, height)
    ns.Style.Box(c)
    return c
end

-- One setting row inside a card: label, optional grey subtitle, control on
-- the right (placed by the caller). Returns the row frame.
local function settingRow(parent, y, height, label, sub, tip, last)
    local P = ns.Style.PALETTE
    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", 1, y)
    row:SetPoint("TOPRIGHT", -1, y)
    row:SetHeight(height)
    dragsWindow(row)
    tooltip(row, label, tip)
    local title = ns.Style.Label(row, 13, P.text)
    title:SetPoint("TOPLEFT", 15, sub and -9 or -(height - 13) / 2)
    title:SetText(label)
    if sub then
        local s = ns.Style.Label(row, 11, P.muted)
        s:SetPoint("TOPLEFT", 15, -27)
        s:SetPoint("RIGHT", row, "RIGHT", -140, 0)
        s:SetText(sub)
    end
    if not last then
        local rule = ns.Style.Rect(row, P.line)
        rule:SetHeight(1)
        rule:SetPoint("BOTTOMLEFT", 15, 0)
        rule:SetPoint("BOTTOMRIGHT", -15, 0)
    end
    return row
end

local function switchRow(parent, y, label, tip, get, set, last)
    local row = settingRow(parent, y, 36, label, nil, tip, last)
    local switch = ns.Style.Switch(row, function(on) set(on) end)
    switch:SetPoint("RIGHT", -15, 0)
    tooltip(switch, label, tip)
    refreshers[#refreshers + 1] = function() switch:SetOn(get()) end
    return y - 36
end

-- "-  value  +" box.
local function stepperRow(parent, y, label, sub, tip, show, change)
    local P = ns.Style.PALETTE
    local row = settingRow(parent, y, 48, label, sub, tip)
    local box = CreateFrame("Frame", nil, row)
    box:SetSize(102, 28)
    box:SetPoint("RIGHT", -15, 0)
    ns.Style.Box(box, P.card, P.border)
    local function side(text, point, direction)
        local b = CreateFrame("Button", nil, box)
        b:SetSize(28, 26)
        b:SetPoint(point, box, point, point == "LEFT" and 1 or -1, 0)
        ns.Style.Hover(b)
        local s = ns.Style.Label(b, 14, P.soft, "CENTER")
        s:SetPoint("CENTER")
        s:SetText(text)
        b:SetScript("OnClick", function() change(direction) end)
        tooltip(b, label, tip)
        return b
    end
    side("-", "LEFT", -1)
    side("+", "RIGHT", 1)
    local value = ns.Style.Label(box, 13, P.text, "CENTER")
    value:SetPoint("CENTER")
    value:SetWidth(44)
    refreshers[#refreshers + 1] = function() value:SetText(show()) end
    return y - 48
end

-- Drop zone ("Drop an item here") and the list under it, in its own card.
local function listCard(parent, x, y, width, height, title, listName, tip)
    local P = ns.Style.PALETTE
    local c = card(parent, x, y, width, height)
    local name = ns.Style.Label(c, 13, P.text)
    name:SetPoint("TOPLEFT", 14, -12)
    name:SetText(title)

    local inner = width - 28
    local drop = CreateFrame("Button", nil, c)
    drop:SetSize(inner, 30)
    drop:SetPoint("TOPLEFT", 14, -32)
    local dropBg = ns.Style.Rect(drop, P.drop, "BACKGROUND")
    dropBg:SetAllPoints()
    ns.Style.Dashed(drop, inner, 30)
    ns.Style.Hover(drop, 0.05)
    local dropText = ns.Style.Label(drop, 11, P.muted, "CENTER")
    dropText:SetPoint("CENTER")
    dropText:SetText("Drop an item here")
    local function take()
        local kind, id = GetCursorInfo()
        if kind == "item" and id then
            ns.Commands.SetList(listName, id)
            ClearCursor()
        end
    end
    drop:SetScript("OnReceiveDrag", take)
    drop:SetScript("OnClick", take)
    tooltip(drop, title, tip)
    frame.drops[listName] = drop

    local top = -68
    local rows = {}
    for i = 1, UI.LIST_ROWS do
        local row = CreateFrame("Frame", nil, c)
        row:SetSize(inner, LIST_ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 14, top - (i - 1) * LIST_ROW_HEIGHT)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16)
        row.icon:SetPoint("LEFT", 1, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local iconBorder = ns.Style.Rect(row, P.dash, "BACKGROUND")
        iconBorder:SetSize(18, 18)
        iconBorder:SetPoint("LEFT", 0, 0)
        row.remove = ns.Style.CrossButton(row, 18, 10, false, function(self)
            if self.itemID then ns.Commands.Remove(self.itemID) end
        end)
        row.remove:SetPoint("RIGHT", 0, 0)
        tooltip(row.remove, "Click to remove", "The item follows the normal rules again.")
        row.label = ns.Style.Label(row, 12, P.text)
        row.label:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.label:SetPoint("RIGHT", row.remove, "LEFT", -4, 0)
        if row.label.SetWordWrap then row.label:SetWordWrap(false) end
        dragsWindow(row)
        row:SetScript("OnEnter", function(self)
            if not (GameTooltip and self.itemID and GameTooltip.SetItemByID) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        rows[i] = row
    end
    local note = ns.Style.Label(c, 11, P.dim)
    note:SetWidth(inner)
    c.rows, c.note = rows, note
    frame.lists[listName] = c
    refreshers[#refreshers + 1] = function()
        local ids = UI.Sorted(ns.db[listName])
        -- With too many entries the last line says how many are not shown.
        local shown = #ids > UI.LIST_ROWS and UI.LIST_ROWS - 1 or #ids
        for i, row in ipairs(rows) do
            local id = i <= shown and ids[i] or nil
            row.itemID, row.remove.itemID = id, id
            if id then
                row.label:SetText(itemLabel(id))
                row.icon:SetTexture(itemIcon(id))
                row:Show()
            else
                row:Hide()
            end
        end
        note:ClearAllPoints()
        if #ids == 0 then
            note:SetPoint("TOPLEFT", 14, top - 4)
            note:SetText("Empty: drag an item from your bags onto the box.")
        elseif #ids > UI.LIST_ROWS then
            note:SetPoint("TOPLEFT", 14, top - shown * LIST_ROW_HEIGHT - 5)
            note:SetText("and " .. (#ids - shown) .. " more (/fji remove <item>)")
        else
            note:SetText("")
        end
    end
    return c
end

local function build()
    local Style, P = ns.Style, ns.Style.PALETTE
    frame = CreateFrame("Frame", "ForeverJunkItemsOptions", UIParent)
    frame:Hide()
    Style.Box(frame, P.window, P.border)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if UISpecialFrames then table.insert(UISpecialFrames, "ForeverJunkItemsOptions") end
    frame.drops, frame.lists = {}, {}
    local db = function() return ns.db end

    -- Header: icon, name, version, close; a line under it.
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", MARGIN, -15)
    icon:SetTexture("Interface\\AddOns\\ForeverJunkItems\\Media\\icon")
    icon:SetTexCoord(0.1, 0.9, 0.06, 0.86)
    local title = Style.Label(frame, 15, P.gold)
    title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
    title:SetText(ns.TITLE)
    local version = Style.Label(frame, 11, P.dim)
    version:SetPoint("LEFT", title, "RIGHT", 8, -1)
    version:SetText(ns.VERSION)
    frame.closeButton = Style.CrossButton(frame, 28, 14, true, function() frame:Hide() end)
    frame.closeButton:SetPoint("TOPRIGHT", -12, -11)
    local rule = Style.Rect(frame, P.line)
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 1, -HEADER)
    rule:SetPoint("TOPRIGHT", -1, -HEADER)

    local inner = WIDTH - 2 * MARGIN
    local y = -HEADER - 16

    -- Status card: what the add-on is doing, this session, main switch.
    local statusTip = "On: Forever Junk Items loots for you and leaves junk behind. The game's own Auto Loot is "
        .. "switched off while this is on, and put back when you turn it off."
    local status = card(frame, MARGIN, y, inner, 72)
    dragsWindow(status)
    status:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Left behind", 1, 0.82, 0)
        GameTooltip:AddLine("This session: " .. ns.session.left .. " items worth " .. ns.Money(ns.session.value) .. ".", 1, 1, 1)
        GameTooltip:AddLine("All time: " .. db().stats.left .. " items.", 1, 1, 1)
        GameTooltip:Show()
    end)
    status:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    local statusTitle = Style.Label(status, 14, P.text)
    statusTitle:SetPoint("TOPLEFT", 16, -14)
    local summary = Style.Label(status, 12, P.muted)
    summary:SetPoint("TOPLEFT", 16, -34)
    summary:SetWidth(inner - 32 - 36 - 14)
    local enabled = Style.Switch(status, function(on) ns.Control.SetEnabled(on) end)
    enabled:SetPoint("RIGHT", -16, 0)
    tooltip(enabled, "Filter loot from enemies", statusTip)
    frame.statusTitle, frame.summary, frame.enabledSwitch = statusTitle, summary, enabled
    refreshers[#refreshers + 1] = function()
        local on = db().enabled
        enabled:SetOn(on)
        statusTitle:SetText(on and "Looting for you" or "Filter off: the game's Auto Loot is used")
        local c = on and P.text or P.muted
        statusTitle:SetTextColor(c[1], c[2], c[3])
        summary:SetText("Left behind this session: " .. ns.session.left .. " items worth "
            .. ns.Money(ns.session.value) .. ". Hold Shift to take everything.")
    end
    y = y - 72 - 14

    -- Looting settings.
    y = heading(frame, "Looting", y)
    local looting = card(frame, MARGIN, y, inner, 4 + 2 * 48 + 4 * 36 + 4)
    local ry = -4
    ry = stepperRow(looting, ry, "Leave grey items worth less than", "The whole stack, at a merchant",
        "Grey items whose whole stack sells for less than this stay on the corpse. Set it to 0 to keep "
        .. "every grey item that sells for something.",
        function() return ns.Money(db().greyMinValue) end,
        function(d) db().greyMinValue = UI.StepGrey(db().greyMinValue, d); UI.Refresh() end)
    ry = stepperRow(looting, ry, "Free bag slots to keep",
        "Then only quest items, greens and better, bags and your materials",
        "When only this many free slots are left, just quest items, green or better items, bags and "
        .. "your profession materials are looted. Items that join a stack you already carry are always looted.",
        function() return tostring(db().reserveSlots) end,
        function(d)
            db().reserveSlots = math.max(UI.RESERVE_MIN, math.min(UI.RESERVE_MAX, db().reserveSlots + d))
            UI.Refresh()
        end)
    ry = switchRow(looting, ry, "Empty corpses I can skin, mine or gather",
        "A corpse can only be skinned once it is empty. With this on, such corpses are looted completely "
        .. "when you have the profession.",
        function() return db().gatherCorpses end, function(v) db().gatherCorpses = v end)
    ry = switchRow(looting, ry, "List what is left behind in chat",
        "One chat line per corpse with the items left behind and what they are worth.",
        function() return db().report end, function(v) db().report = v end)
    ry = switchRow(looting, ry, "Chime for rare or better items",
        "A short chime when a blue or purple item drops, so you do not miss it. Type /fji sound to hear it.",
        function() return db().rareSound end, function(v) db().rareSound = v end)
    switchRow(looting, ry, "Show minimap button",
        "Left-click opens these options, right-click turns the filter on or off. Drag it along the "
        .. "minimap edge. Without it, type /fji.",
        function() return db().minimap.shown end, function(v) ns.MinimapButton.SetShown(v) end, true)
    y = y - (4 + 2 * 48 + 4 * 36 + 4) - 14

    -- The two lists side by side, down to the footer.
    y = heading(frame, "Your lists", y)
    local gap = 10
    local half = (inner - gap) / 2
    local listHeight = HEIGHT - FOOTER - 14 + y
    listCard(frame, MARGIN, y, half, listHeight, "Always loot", "always",
        "Drag an item from your bags here: it will always be looted.")
    listCard(frame, MARGIN + half + gap, y, half, listHeight, "Never loot", "never",
        "Drag an item from your bags here: it will stay on corpses.")

    -- Footer: professions.
    local footRule = Style.Rect(frame, P.line)
    footRule:SetHeight(1)
    footRule:SetPoint("BOTTOMLEFT", 1, FOOTER)
    footRule:SetPoint("BOTTOMRIGHT", -1, FOOTER)
    local professions = Style.Label(frame, 11, P.dim)
    professions:SetPoint("LEFT", frame, "BOTTOMLEFT", MARGIN, FOOTER / 2)
    professions:SetWidth(inner)
    frame.professions = professions
    refreshers[#refreshers + 1] = function()
        local list = ns.Professions.Describe()
        professions:SetText(list and ("Your professions: " .. list .. ". Their materials are always looted.")
            or "Your professions: none found yet. Open your skills (K) once if the Professions header is folded.")
    end
end

function UI.Create()
    -- Built on first open; nothing to do at login.
end

function UI.Refresh()
    if not frame or not frame:IsShown() then return end
    for _, refresh in ipairs(refreshers) do refresh() end
end

function UI.Open()
    if not ns.db then return end
    if not frame then build() end
    frame:Show()
    UI.Refresh()
end

function UI.Close()
    if frame then frame:Hide() end
end

function UI.IsShown()
    return frame ~= nil and frame:IsShown()
end
