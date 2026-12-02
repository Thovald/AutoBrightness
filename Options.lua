local _, Priv = ...
local Main = Priv.Main
local Config = Priv.Config

local AceConfig = LibStub("AceConfig-3.0")
local AceConfigDialog = LibStub("AceConfigDialog-3.0")
local AceConfigRegistry = LibStub("AceConfigRegistry-3.0")
local AceDBOptions = LibStub("AceDBOptions-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale("AutoBrightness")

local pairs, ipairs 
    = pairs, ipairs

local MENU_WIDTH = 590
local MENU_HEIGHT = 480
local MENU_HEIGHT_MIN = 590
local MENU_HEIGHT_MAX = 480

local selectedEntry

------------------
-- UI Data
------------------

local DEFAULT_ENTRY_SETTINGS = {
    gamma = 1.2,
    brightness = 60,
    contrast = 75,
}

local DEFAULT_ENTRIES = {
    {
        defaultEntryId = "waycrest_manor",
        name = "Waycrest Manor",
        zoneId = "279",
    },
    {
        defaultEntryId = "darkheart_thicket",
        name = "Darkheart Thicket",
        zoneId = "733",
    },
    {
        defaultEntryId = "black_rook_hold",
        name = "Black Rook Hold",
        zoneId = "245",
    },
    {
        defaultEntryId = "neltharus",
        name = "Neltharus",
        zoneId = "431",
    },
    {
        defaultEntryId = "sanguine_depths",
        name = "Sanguine Depths",
        zoneId = "412",
    },

}

-- Defaults present before entries had stable IDs; missing ones were already deleted.
local LEGACY_DEFAULT_ENTRIES = {
    waycrest_manor = { name = "Waycrest Manor", zoneId = "279" },
    darkheart_thicket = { name = "Darkheart Thicket", zoneId = "733" },
    black_rook_hold = { name = "Black Rook Hold", zoneId = "245" },
    neltharus = { name = "Neltharus", zoneId = "431" },
}

function Config.GetDefaultProfile()
    local defaultProfile = {
        useAutoDefault = true,
        autoDefault = nil, -- read from current game settings
        defaultEntriesAdded = false,
        defaultEntriesMigrationVersion = 0,
        removedDefaultEntries = {},
        lastState = nil, -- "default" or "custom" on zone updates
        default = {
            gamma = 1,
            brightness = 50,
            contrast = 50,
        },
        custom = {},
    }

    return defaultProfile
end

local function FindDefaultEntry(info, matchName)
    for _, entry in ipairs(Priv.db.custom) do
        if entry.defaultEntryId == info.defaultEntryId
            or entry.zoneId == info.zoneId
            or (matchName and entry.name == info.name) then
            return entry
        end
    end
end

function Config.AddDefaultEntries()
    Priv.db.removedDefaultEntries = Priv.db.removedDefaultEntries or {}

    if Priv.db.defaultEntriesAdded and (Priv.db.defaultEntriesMigrationVersion or 0) < 1 then
        for id, info in pairs(LEGACY_DEFAULT_ENTRIES) do
            if not FindDefaultEntry({ defaultEntryId = id, name = info.name, zoneId = info.zoneId }, true) then
                Priv.db.removedDefaultEntries[id] = true
            end
        end
        Priv.db.defaultEntriesMigrationVersion = 1
    end

    for _, info in ipairs(DEFAULT_ENTRIES) do
        local entry = FindDefaultEntry(info)
        if entry then
            entry.defaultEntryId = info.defaultEntryId
        elseif not Priv.db.removedDefaultEntries[info.defaultEntryId] then
            local newEntry = CopyTable(info)
            for setting, value in pairs(DEFAULT_ENTRY_SETTINGS) do
                if newEntry[setting] == nil then
                    newEntry[setting] = value
                end
            end
            tinsert(Priv.db.custom, newEntry)
        end
    end

    Priv.db.defaultEntriesAdded = true
end

function Config.MarkDefaultEntryRemoved(entry)
    if entry.defaultEntryId then
        Priv.db.removedDefaultEntries[entry.defaultEntryId] = true
    end
end

function Config.SetSelectedEntry(profileChanged)
    -- getting new entry on profilechange or if selected entry doesn't exist anymore
    if (not profileChanged) and selectedEntry and Priv.db.custom[selectedEntry] then
        return
    end

    selectedEntry = nil
    for index in ipairs(Priv.db.custom) do
        selectedEntry = index
        break
    end
end

------------------
-- UI Logic
------------------

local function RefreshUI()
    AceConfigRegistry:NotifyChange("AutoBrightness")
end

local function GetZoneEntries()
    local entries = {}
    for _, entry in ipairs(Priv.db.custom) do
        tinsert(entries, entry.name)
    end
    return entries
end

local function GetPreferredId(zoneId, zoneGroupId)
    if zoneGroupId ~= "nil" and  zoneGroupId ~= L["unknown"] then
        return zoneGroupId
    else
        return zoneId
    end
end

local function CreateNewEntry()
    local newEntry = CopyTable(DEFAULT_ENTRY_SETTINGS)
    local zoneId, zoneGroupId, zoneName = Main.GetCurrentZoneInfo()
    newEntry.zoneId = GetPreferredId(zoneId, zoneGroupId)
    newEntry.name = zoneName
    tinsert(Priv.db.custom, newEntry)
    selectedEntry = #Priv.db.custom
    RefreshUI()
    Main.UpdateState()
    return newEntry
end

local function DeleteSelectedEntry()
    if selectedEntry and Priv.db.custom[selectedEntry] then
        Config.MarkDefaultEntryRemoved(Priv.db.custom[selectedEntry])
        table.remove(Priv.db.custom, selectedEntry)
        Config.SetSelectedEntry()
        RefreshUI()
        Main.UpdateState()
    end
end

local function ShouldDisableEntry()
    return (not Priv.db.custom[selectedEntry]) or not Priv.db.custom[selectedEntry].zoneId
end

local GetterCustom = function(key, default)
    if default then
        return function(_, value)
            return Priv.db.default[key]
        end
    else
        return function(_, value)
            return Priv.db.custom[selectedEntry] and Priv.db.custom[selectedEntry][key]
        end
    end
end

local SetterCustom = function(key, default)
    if default then
        return function(_, value)
            Priv.db.default[key] = value
            Main.UpdateState()
        end
    else
        return function(_, value)
            Priv.db.custom[selectedEntry][key] = value
            Main.UpdateState()
        end
    end
end



------------------
-- UI Layout
------------------

local OPTIONS_MENU = {
    type = "group",
    name = "Auto Brightness",
    childGroups = "tab",
    args = {
        setup = {
            name = L["tabName_settings"],
            type = "group",
            childGroups = "tab",
            order = 1,
            args = {
                header_defaults = {
                    type = "header",
                    name = L["header_default"],
                    order = 1,
                },
                descr_defaults = {
                    type = "description",
                    name = L["descr_default"].."|n ",
                    fontSize = "medium",
                    order = 2,
                },
                toggle_autoDefault = {
                    type = "toggle",
                    name = L["toggle_autoDefault"],
                    desc = L["desc_autoDefault"],
                    get = function(info) return Priv.db.useAutoDefault end,
                    set = function(info, value)
                        Priv.db.useAutoDefault = value
                        Main.UpdateState()
                        end,
                    width = 1.5,
                    order = 3,
                },
                spacer1 = {
                    type = "description",
                    name = "",
                    width = 1.5,
                    order = 4,
                },
                slider_defaultGamma = {
                    type = "range",
                    name = L["gamma"],
                    width = 1,
                    min = 0,
                    max = 2,
                    bigStep = 0.1,
                    get = GetterCustom("gamma", true),
                    set = SetterCustom("gamma", true),
                    disabled = function() return Priv.db.useAutoDefault end,
                    order = 10,
                },
                slider_defaultBrightness = {
                    type = "range",
                    name = L["brightness"],
                    width = 1,
                    min = 0,
                    max = 100,
                    bigStep = 1,
                    get = GetterCustom("brightness", true),
                    set = SetterCustom("brightness", true),
                    disabled = function() return Priv.db.useAutoDefault end,
                    order = 11,
                },
                slider_defaultContrast = {
                    type = "range",
                    name = L["contrast"],
                    width = 1,
                    min = 0,
                    max = 100,
                    bigStep = 1,
                    get = GetterCustom("contrast", true),
                    set = SetterCustom("contrast", true),
                    disabled = function() return Priv.db.useAutoDefault end,
                    order = 12,
                },
                spacerVertical = {
                    type = "description",
                    name = " |n ",
                    width = "full",
                    order = 13,
                },

                header_custom = {
                    type = "header",
                    name = L["header_custom"],
                    order = 20,
                },
                descr_custom = {
                    type = "description",
                    name = L["descr_custom"].."|n ",
                    fontSize = "medium",
                    order = 21,
                },
                dropdown_custom = {
                    name = L["dropdown_custom"],
                    type = "select",
                    values = function() return GetZoneEntries() end,
                    get = function() return selectedEntry end,
                    set = function(_, value) selectedEntry = value end,
                    order = 25,
                },
                button_new = {
                    type = "execute",
                    name = L["newEmtry"],
                    func = function() CreateNewEntry() end,
                    order = 26
                },
                button_delete = {
                    type = "execute",
                    name = L["deleteEntry"],
                    func = function() DeleteSelectedEntry() end,
                    confirm = true,
                    order = 27
                },
                entry_customName = {
                    type = "input",
                    name = L["entryName"],
                    get = GetterCustom("name"),
                    set = SetterCustom("name"),
                    disabled = function() return not Priv.db.custom[selectedEntry] end,
                    order = 30,
                },
                entry_customId = {
                    type = "input",
                    name = L["zoneID"],
                    get = GetterCustom("zoneId"),
                    set = SetterCustom("zoneId"),
                    disabled = function() return not Priv.db.custom[selectedEntry] end,
                    order = 31,
                },
                 spacer2 = {
                    type = "description",
                    name = "",
                    width = 1,
                    order = 32,
                },
                slider_customGamma = {
                    type = "range",
                    name = L["gamma"],
                    width = 1,
                    min = 0,
                    max = 2.8,
                    bigStep = 0.1,
                    get = GetterCustom("gamma"),
                    set = SetterCustom("gamma"),
                    disabled = ShouldDisableEntry,
                    order = 40,
                },
                slider_customBrightness = {
                    type = "range",
                    name = L["brightness"],
                    width = 1,
                    min = 0,
                    max = 100,
                    bigStep = 1,
                    get = GetterCustom("brightness"),
                    set = SetterCustom("brightness"),
                    disabled = ShouldDisableEntry,
                    order = 41,
                },
                slider_customContrast = {
                    type = "range",
                    name = L["contrast"],
                    width = 1,
                    min = 0,
                    max = 100,
                    bigStep = 1,
                    get = GetterCustom("contrast"),
                    set = SetterCustom("contrast"),
                    disabled = ShouldDisableEntry,
                    order = 42,
                },
            },
        },
        -- profiles is set later when db has actually been initialized
    },
}

------------------
-- Setup
------------------

local function OnOptionsClose()
    if Main.blizzFrame:IsVisible() then
        return
    end
end

local function OnOptionsOpen(frame)
    -- stopping Ace menu while Blizz menu is open.
    if frame ~= Main.blizzFrame and Main.blizzFrame:IsVisible() then
        frame:Hide()
        return
    end
end

local function SetHooksForBlizzard()
    Main.blizzFrame:HookScript("OnShow", function() OnOptionsOpen(Main.blizzFrame) end)
    Main.blizzFrame:HookScript("OnHide", function() OnOptionsClose() end)
end

local function SetHooksForAce()
    hooksecurefunc(AceConfigDialog, "Open", function(_, appName)
        -- this runs every time an option is changed, not just when menu opens.
        if appName ~= "AutoBrightness" then return end

        local f = AceConfigDialog.OpenFrames[appName]
        if not f then return end

        local frame = f.frame
        f:SetStatusText(L["chatCommands"].." /autobrightness /autob")

        if not Priv.isAceHooked then
            frame:SetResizeBounds(MENU_WIDTH, MENU_HEIGHT_MIN, MENU_WIDTH, MENU_HEIGHT_MAX)
            frame:HookScript("OnShow", function() OnOptionsOpen(frame) end)
            frame:HookScript("OnHide", function() OnOptionsClose() end)
            Priv.isAceHooked = true
            OnOptionsOpen(frame) -- need to run this manually on first open
        end
    end)
end

local function SetHooksForMenus()
    SetHooksForBlizzard()
    SetHooksForAce()
end

function Config.RegisterOptions()
    OPTIONS_MENU.args.profiles = AceDBOptions:GetOptionsTable(Priv.AceDB)

    AceConfig:RegisterOptionsTable("AutoBrightness", OPTIONS_MENU)
    AceConfigDialog:SetDefaultSize("AutoBrightness", MENU_WIDTH, MENU_HEIGHT)
    Main.blizzFrame = AceConfigDialog:AddToBlizOptions("AutoBrightness", "Auto Brightness")

    SLASH_AUTOBRIGHTNESS1 = "/autobrightness"
    SLASH_AUTOBRIGHTNESS2 = "/autob"
    SlashCmdList["AUTOBRIGHTNESS"] = function()
        if AceConfigDialog.OpenFrames["AutoBrightness"] then
            AceConfigDialog:Close("AutoBrightness")
        else
            AceConfigDialog:Open("AutoBrightness")
        end
    end

    SetHooksForMenus()

    -- C_Timer.After(1, function()
    --     AceConfigDialog:Open("AutoBrightness")
    -- end)
end
