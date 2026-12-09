-- Flat dark style of the options window: panels with a 1 px border drawn
-- with plain textures (no template), one gold accent, grey for notes.
local _, ns = ...

local Style = {}
ns.Style = Style

Style.PALETTE = {
    window = { 0.082, 0.090, 0.106 }, card = { 0.106, 0.118, 0.137 }, border = { 0.169, 0.184, 0.212 },
    line = { 0.137, 0.149, 0.173 }, track = { 0.165, 0.180, 0.208 }, text = { 0.91, 0.90, 0.88 },
    soft = { 0.765, 0.776, 0.800 }, muted = { 0.608, 0.627, 0.659 }, dim = { 0.49, 0.51, 0.54 },
    gold = { 0.886, 0.706, 0.298 }, ink = { 0.10, 0.08, 0.02 }, drop = { 0.090, 0.098, 0.114 },
    dash = { 0.227, 0.247, 0.282 }, knobOff = { 0.49, 0.51, 0.54 },
}

local function rgb(texture, color, alpha)
    texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
end
Style.Color = rgb

-- Background and 1 px border on a frame.
function Style.Box(frame, background, border)
    local P = Style.PALETTE
    frame.bg = frame:CreateTexture(nil, "BACKGROUND")
    frame.bg:SetAllPoints()
    rgb(frame.bg, background or P.card)
    local color = border or P.border
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
        { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetPoint(side[1], frame, side[1], 0, 0)
        edge:SetPoint(side[2], frame, side[2], 0, 0)
        if side[3] then edge:SetWidth(side[3]) else edge:SetHeight(side[4]) end
        rgb(edge, color)
    end
    return frame
end

-- Dashed 1 px border for a frame of the given size.
function Style.Dashed(frame, width, height, color)
    local DASH, GAP = 4, 3
    color = color or Style.PALETTE.dash
    local function dash(point, x, y, w, h)
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetPoint(point, frame, point, x, y)
        t:SetSize(w, h)
        rgb(t, color)
    end
    local x = 0
    while x < width do
        local w = math.min(DASH, width - x)
        dash("TOPLEFT", x, 0, w, 1)
        dash("BOTTOMLEFT", x, 0, w, 1)
        x = x + DASH + GAP
    end
    local y = 0
    while y < height do
        local h = math.min(DASH, height - y)
        dash("TOPLEFT", 0, -y, 1, h)
        dash("TOPRIGHT", 0, -y, 1, h)
        y = y + DASH + GAP
    end
end

-- A plain coloured rectangle (separators).
function Style.Rect(parent, color, layer)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK")
    rgb(texture, color)
    return texture
end

-- Text at a given size and colour in the game's font.
function Style.Label(parent, size, color, justify)
    local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetJustifyH(justify or "LEFT")
    if text.GetFont then
        local file, _, flags = text:GetFont()
        if file then text:SetFont(file, size or 12, flags) end
    end
    local c = color or Style.PALETTE.text
    text:SetTextColor(c[1], c[2], c[3])
    return text
end

-- Mouse-over tint for buttons.
function Style.Hover(button, alpha)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, alpha or 0.08)
    return hover
end

-- Small square button with a grey cross (close, remove).
function Style.CrossButton(parent, size, crossSize, boxed, onClick)
    local P = Style.PALETTE
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    if boxed then Style.Box(button, P.card, P.border) end
    Style.Hover(button)
    local cross = button:CreateTexture(nil, "ARTWORK")
    cross:SetSize(crossSize, crossSize)
    cross:SetPoint("CENTER")
    cross:SetTexture("Interface\\Buttons\\UI-StopButton")
    if not boxed then cross:SetVertexColor(0.7, 0.7, 0.7) end
    button:SetScript("OnClick", onClick)
    return button
end

-- Light knob on the gold track: on and off read at a glance (in game 2026-12-09
-- the dark knob was hard to see).
local KNOB_ON = { 0.98, 0.96, 0.90 }

-- Flat on/off switch: a 36x20 track with a knob, gold when on, grey when off.
-- onClick receives the new state.
function Style.Switch(parent, onClick)
    local P = Style.PALETTE
    local switch = CreateFrame("Button", nil, parent)
    switch:SetSize(36, 20)
    switch.track = switch:CreateTexture(nil, "BACKGROUND")
    switch.track:SetAllPoints()
    switch.knob = switch:CreateTexture(nil, "ARTWORK")
    switch.knob:SetSize(16, 16)
    Style.Hover(switch, 0.06)
    function switch.SetOn(self, on)
        self.on = on and true or false
        rgb(self.track, self.on and P.gold or P.track)
        rgb(self.knob, self.on and KNOB_ON or P.knobOff)
        self.knob:ClearAllPoints()
        if self.on then
            self.knob:SetPoint("RIGHT", self, "RIGHT", -2, 0)
        else
            self.knob:SetPoint("LEFT", self, "LEFT", 2, 0)
        end
    end
    switch:SetScript("OnClick", function(self)
        self:SetOn(not self.on)
        if onClick then onClick(self.on) end
    end)
    switch:SetOn(false)
    return switch
end
