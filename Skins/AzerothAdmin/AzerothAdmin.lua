-- DragonUI_AddOnSkins — AzerothAdmin skin.
--
-- AzerothAdmin builds every window out of flat, solid-colour textures once, in
-- OnInitialize, and has no repaint of its own: its "Update Changes" button only
-- stores a palette for the next reload. So this skin re-tints those textures in
-- place instead of rebuilding frames — no anchor, size, script or saved value is
-- touched — and the toggle-off path puts back exactly what it found.
--
-- Painted here:
--   * the main window, both popups and the mini menu: dark ground + 1px rim;
--   * every flat panel, band and scroll row: the same ground, one shade darker;
--   * every button: DragonUI's dark button, the tab row in the gold accent;
--   * the logo and the header lines: the gold accent, or a dimmed white.
-- Font objects, icons and the addon's own palette are never modified, so its
-- colour presets and this skin can be used side by side.

local ADDON_NAME, addon = ...

local L = addon.L
local media = addon.media     -- centralized palette (utils/media.lua)
local deco = addon.deco       -- shared option helpers (utils/decorate.lua)

local AAS = {}
addon.AzerothAdminSkin = AAS

local SKIN_KEY = "azerothadmin"

-- A flat white square, tinted per line: the client ships no 1px border art.
local WHITE = [[Interface\Buttons\WHITE8X8]]

-- What this skin has touched, so the toggle-off path can undo all of it.
local touched = {}        -- texture -> true
local original = {}       -- texture -> { r, g, b, a }, nil when unreadable
local kindOf = {}         -- texture -> "window" | "panel" | "button"
local originalText = {}   -- fontstring -> { r, g, b }, false when unreadable

-- Created once per frame and then shown or hidden, so toggling never leaks.
local linesOf = {}        -- frame -> { rims = { ... }, accents = { ... } }
local wearing = {}        -- frame -> true, rebuilt on every paint

local active = false
local installed = false
local hookedBuild = false

-- The four window shells, and the two tab bands that take an accent underline.
local WINDOWS = {
    ma_bgframe = true,
    ma_popupframe = true,
    ma_popup2frame = true,
    ma_minibgframe = true,
}
local BANDS = {
    ma_menubgframe = true,
    ma_popmenubgframe = true,
}

-- FrameLib groups worth painting, taken from what this build actually creates.
-- "hidden" and "noneyet" hold frames meant to stay invisible, so they are
-- skipped on purpose; "server_special" is a single panel in the server section.
local GROUPS = {
    "bg", "tabbuttons", "minimenu", "popup", "popup2",
    "main", "char", "tele", "ticket", "misc", "server", "server_special", "npc", "go",
}


-- ============================================================================
-- HELPERS
-- ============================================================================

local function objectType(region)
    if region and region.GetObjectType then return region:GetObjectType() end
end

-- The addon table, once AzerothAdmin's own files have loaded.
local function azeroth()
    local A = _G.AzerothAdmin
    if type(A) == "table" and type(A.CreateFrames) == "function" then return A end
end

-- FrameLib files every frame and button it builds under a group name.
local function group(name)
    local lib = _G.FrameLib
    local groups = lib and lib.group
    return groups and groups[name]
end

-- FrameLib gives each frame and button exactly one flat BACKGROUND texture; that
-- texture IS the window or button surface, so it is what a skin has to recolour.
local function ground(frame)
    if not (frame and frame.GetRegions) then return nil end
    for _, region in ipairs({ frame:GetRegions() }) do
        if objectType(region) == "Texture"
            and region.GetDrawLayer and region:GetDrawLayer() == "BACKGROUND" then
            return region
        end
    end
end

-- One place for every colour this skin uses: the palette comes from DragonUI's
-- media table, so a future palette change reaches this skin for free.
local function palette()
    local backdrop = media:GetBackdropColor()
    local border = media:GetBorderColor()
    local accent = media:GetAccentColor()
    local alpha = deco.getPanelAlpha(SKIN_KEY)
    local bright = math.min(1, alpha + 0.05)
    return {
        window = { backdrop[1], backdrop[2], backdrop[3], alpha },
        panel  = { backdrop[1] * 0.8, backdrop[2] * 0.8, backdrop[3] * 0.8, alpha },
        band   = { backdrop[1] * 0.55, backdrop[2] * 0.55, backdrop[3] * 0.55, bright },
        button = { 0.14, 0.14, 0.145, bright },
        rim    = { border[1], border[2], border[3], 0.9 },
        accent = { accent[1], accent[2], accent[3], 0.55 },
        gold   = { accent[1], accent[2], accent[3] },
        text   = { 0.94, 0.94, 0.94 },
        dim    = { 0.6, 0.6, 0.62 },
    }
end

-- Records a texture's own colour the first time it is painted. Some clients do
-- not answer GetVertexColor; kindOf then drives the restore instead.
local function remember(tex, kind)
    if touched[tex] then return end
    touched[tex] = true
    kindOf[tex] = kind or "panel"
    local ok, r, g, b, a = pcall(tex.GetVertexColor, tex)
    if ok and type(r) == "number" then
        original[tex] = { r, g, b, a or 1 }
    end
end

local function tint(tex, kind, colour)
    if not tex then return end
    remember(tex, kind)
    tex:SetVertexColor(colour[1], colour[2], colour[3], colour[4] or 1)
end

-- Puts one texture back: the colour it had, or — when the client cannot report
-- it — the colour AzerothAdmin itself paints for that role in its current style.
local function unrecolour(tex)
    local colour = original[tex]
    if colour then
        tex:SetVertexColor(colour[1], colour[2], colour[3], colour[4])
        return
    end
    local A = azeroth()
    local style = A and A.db and A.db.profile and A.db.profile.style
    if not style then return end
    local kind = kindOf[tex] or "panel"
    local rgb, alpha
    if kind == "window" then
        rgb, alpha = style.color.backgrounds, style.transparency.backgrounds
    elseif kind == "button" then
        rgb, alpha = style.color.buttons, style.transparency.buttons
    else
        rgb, alpha = style.color.frames, style.transparency.frames
    end
    if type(rgb) == "table" then
        tex:SetVertexColor(rgb.r or 1, rgb.g or 1, rgb.b or 1, tonumber(alpha) or 1)
    end
end

local function recolourText(fontString, colour)
    if not (fontString and fontString.SetTextColor) then return end
    if originalText[fontString] == nil then
        local ok, r, g, b = pcall(fontString.GetTextColor, fontString)
        originalText[fontString] = (ok and type(r) == "number") and { r, g, b } or false
    end
    fontString:SetTextColor(colour[1], colour[2], colour[3])
end

-- One hairline; "horizontal" picks the axis the thickness applies to.
local function hairline(frame, from, fromX, fromY, to, toX, toY, thickness, horizontal)
    local tex = frame:CreateTexture(nil, "OVERLAY")
    tex:SetTexture(WHITE)
    tex:SetPoint(from, frame, from, fromX, fromY)
    tex:SetPoint(to, frame, to, toX, toY)
    if horizontal then
        tex:SetHeight(thickness)
    else
        tex:SetWidth(thickness)
    end
    return tex
end

-- A frame's rim: four 1px sides plus the two candidate accent lines. Built once
-- and then only recoloured or shown, so repeated paints stay cheap.
local function buildLines(frame)
    local set = {
        rims = {
            hairline(frame, "TOPLEFT", 0, 0, "TOPRIGHT", 0, 0, 1, true),
            hairline(frame, "BOTTOMLEFT", 0, 0, "BOTTOMRIGHT", 0, 0, 1, true),
            hairline(frame, "TOPLEFT", 0, 0, "BOTTOMLEFT", 0, 0, 1, false),
            hairline(frame, "TOPRIGHT", 0, 0, "BOTTOMRIGHT", 0, 0, 1, false),
        },
        accents = {
            -- Inside the top edge, for a window.
            hairline(frame, "TOPLEFT", 0, -1, "TOPRIGHT", 0, -1, 1, true),
            -- Inside the bottom edge, for a tab band.
            hairline(frame, "BOTTOMLEFT", 0, 1, "BOTTOMRIGHT", 0, 1, 1, true),
        },
    }
    return set
end

-- Shows the rim plus one accent line on "frame".
function AAS.Dress(frame, c, accentEdge)
    local set = linesOf[frame]
    if not set then
        set = buildLines(frame)
        linesOf[frame] = set
    end
    for i = 1, #set.rims do
        local tex = set.rims[i]
        tex:SetVertexColor(c.rim[1], c.rim[2], c.rim[3], c.rim[4])
        tex:Show()
    end
    local top, bottom = set.accents[1], set.accents[2]
    local shown, hidden = top, bottom
    if accentEdge == "bottom" then
        shown, hidden = bottom, top
    end
    shown:SetVertexColor(c.accent[1], c.accent[2], c.accent[3], c.accent[4])
    shown:Show()
    hidden:Hide()
    wearing[frame] = true
end


-- ============================================================================
-- PAINT / UNPAINT
-- ============================================================================

-- Idempotent: re-running it only re-applies colours, which is what the opacity
-- slider and a repaint use. Returns false while AzerothAdmin has no frames yet.
function AAS.Paint()
    if not active then return false end
    if not (_G.ma_bgframe and _G.FrameLib) then return false end
    local c = palette()
    local done = {}

    for name in pairs(WINDOWS) do
        local frame = _G[name]
        if frame then
            done[frame] = true
            tint(ground(frame), "window", c.window)
            AAS.Dress(frame, c, "top")
        end
    end

    local logo = _G.ma_logoframe and ground(_G.ma_logoframe)
    if logo then
        tint(logo, "panel", { c.gold[1], c.gold[2], c.gold[3], 0.9 })
    end

    for _, name in ipairs(GROUPS) do
        local list = group(name)
        if list then
            for _, frame in ipairs(list) do
                if not done[frame] then
                    done[frame] = true
                    local isButton = objectType(frame) == "Button"
                    local frameName = frame.GetName and frame:GetName()
                    if frameName and BANDS[frameName] then
                        tint(ground(frame), "panel", c.band)
                        AAS.Dress(frame, c, "bottom")
                    else
                        tint(ground(frame), isButton and "button" or "panel",
                             isButton and c.button or c.panel)
                        if isButton then
                            recolourText(frame.GetFontString and frame:GetFontString(),
                                         name == "tabbuttons" and c.gold or c.text)
                        end
                    end
                end
            end
        end
    end

    recolourText(_G.ma_toptext, c.gold)
    recolourText(_G.ma_top2text, c.text)
    recolourText(_G.ma_revtext, c.dim)
    return true
end

function AAS.Unpaint()
    for tex in pairs(touched) do
        unrecolour(tex)
    end
    for _, set in pairs(linesOf) do
        for i = 1, #set.rims do set.rims[i]:Hide() end
        for i = 1, #set.accents do set.accents[i]:Hide() end
    end
    for fontString, colour in pairs(originalText) do
        if colour then
            fontString:SetTextColor(colour[1], colour[2], colour[3])
        end
    end
    touched, original, kindOf, originalText, wearing = {}, {}, {}, {}, {}
end


-- ============================================================================
-- LIFECYCLE (Core calls these)
-- ============================================================================

function AAS.Install()
    if installed then
        if active then AAS.Paint() end
        return true
    end
    local A = azeroth()
    if not A then return false end
    installed = true
    if not hookedBuild then
        hookedBuild = true
        -- A reload rebuilds every frame from the palette: drop everything that
        -- pointed at the old frames and paint the new set.
        hooksecurefunc(A, "CreateFrames", function()
            touched, original, kindOf, originalText, wearing = {}, {}, {}, {}, {}
            linesOf = {}
            if active then AAS.Paint() end
        end)
    end
    if active then AAS.Paint() end
    return true
end

function AAS.Apply()
    active = true
    if not AAS.Install() then
        active = false
        return false
    end
    return AAS.Paint()
end

-- BOOT ONLY: installs the hook and repaints; never writes settings.
function AAS.Restore()
    if not AAS.Install() then return false end
    if addon:GetSkinEnabled(SKIN_KEY) then
        active = true
        AAS.Paint()
    end
    return true
end

function AAS.Uninstall()
    active = false
    AAS.Unpaint()
end

function AAS.IsWorn()
    return active and next(touched) ~= nil
end

-- Repaints after the opacity slider moves.
function AAS.Repaint()
    if active then AAS.Paint() end
end


-- ============================================================================
-- FIRST RUN
-- ============================================================================

-- The request behind this skin was "make the admin window look like DragonUI",
-- so it starts ON for a player who has never touched the toggle. A recorded
-- choice — on or off — always wins, and this never writes the flag itself.
local function enableForFirstTime()
    local db = _G.DragonUI_AddOnSkinsDB
    local profile = db and db.profile and db.profile.skins and db.profile.skins[SKIN_KEY]
    local settings = addon.settings
    if (settings and settings[SKIN_KEY] ~= nil) or (profile and profile.enabled ~= nil) then
        return
    end
    if addon:IsSkinAvailable(SKIN_KEY) then
        addon:SetSkinEnabled(SKIN_KEY, true)
        addon:RefreshSkin(SKIN_KEY)
    end
end

local firstRun = CreateFrame("Frame")
firstRun:RegisterEvent("PLAYER_LOGIN")
firstRun:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    self:SetScript("OnEvent", nil)
    enableForFirstTime()
end)


-- ============================================================================
-- REGISTRATION
-- ============================================================================

addon:RegisterSkin(SKIN_KEY, "AzerothAdmin", {
    install   = AAS.Install,
    apply     = AAS.Apply,
    restore   = AAS.Restore,
    isWorn    = AAS.IsWorn,
    uninstall = AAS.Uninstall,

    -- Anything that comes out of the locale table must be a function: this file
    -- loads before the locale proxy is re-pointed (see Core.lua resolveMeta).
    label       = function() return L["AzerothAdmin Skin"] end,
    desc        = function() return L["DragonUI panels, borders and gold accents for AzerothAdmin."] end,
    toggleLabel = function() return L["Enable AzerothAdmin Skin"] end,
    toggleDesc  = function() return L["Enable the DragonUI skin for AzerothAdmin."] end,

    options = function(section, C, available)
        deco.addPanelAlphaSlider(section, C, available, {
            skinKey = SKIN_KEY,
            label = L["Background Opacity"],
            desc = L["Opacity of the AzerothAdmin windows."],
            onChanged = AAS.Repaint,
        })
    end,
})
