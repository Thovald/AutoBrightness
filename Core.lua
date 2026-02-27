local _, Priv = ...
local L = LibStub("AceLocale-3.0"):GetLocale("AutoBrightness")
Priv.Main = {}
Priv.Config = {}
Priv.db = {} -- is referencing Priv.AceDB.profile any time the profile changes

local Main = Priv.Main
local Config = Priv.Config

local applyingCVars = false
local afterCombatQueue = {}
local zoneSettings

-- this is a copy of db's default settings.
-- it's used to apply defaults when user logs out.
-- can't read the default values from db during that, so we read them from this copy.
local localDefaultSettings

local ipairs, SetCVar, GetCVar = ipairs, SetCVar, GetCVar

local TRACKER_CVARS = {
    Gamma = true,
    Brightness = true,
    Contrast = true,
}

local CVAR_TO_KEY = {
    Gamma = "gamma",
    Brightness = "brightness",
    Contrast = "contrast",
}

------------------
-- Setup
------------------

Main.frame = CreateFrame("Frame")
Main.frame:RegisterEvent("ADDON_LOADED")
Main.frame:RegisterEvent("PLAYER_LOGIN")
Main.frame:RegisterEvent("PLAYER_LOGOUT")
Main.frame:RegisterEvent("PLAYER_ENTERING_WORLD")
Main.frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
Main.frame:RegisterEvent("PLAYER_REGEN_ENABLED")
Main.frame:RegisterEvent("CVAR_UPDATE")


function Priv:OnProfileChanged()
    Priv.db = Priv.AceDB.profile
    Config.SetSelectedEntry(true)
    if not Priv.db.autoDefault then
        Main.SnapshotDefaults()
    end
    Main.UpdateState()
end

function Priv:OnNewProfileCreated()
    Priv.db = Priv.AceDB.profile
    Config.AddDefaultEntries()
    Priv:OnProfileChanged()
end

------------------
-- Misc
------------------

function Main.GetErrorTitleString()
    return "|cff80ffffAuto Brightness: |r"
end

function Main.ColorString(string, clr)
    local clrTable = {
        red = "|cffff3b3b",
        green = "|cff3bff3b",
        blue = "|cff80ffff",
        gold = "|cFFFFD100",
    }

    local clrString = clrTable[clr]
    if clrString then
        return clrString .. string .. "|r"
    else
        return string
    end
end

local function PrintSnapshotwarning()
    local title = Main.GetErrorTitleString()
    local text = L["snapshotwarning"]
    print(title..text)
end

------------------
-- Logic
------------------

local function UpdateLocalDefaults()
    local settings
    if Priv.db.useAutoDefault then
        settings = Priv.db.autoDefault
    else
        settings = Priv.db.default
    end

    localDefaultSettings = CopyTable(settings)
end

function Main.GetCurrentZoneInfo()
    local zoneName = GetZoneText() or L["unknown"]
    local zoneId = C_Map.GetBestMapForUnit("player")

    if not zoneId then
        return L["unknown"], L["unknown"], zoneName
    end

    local zoneGroupId = C_Map.GetMapGroupID(zoneId)
    return tostring(zoneId), tostring(zoneGroupId), zoneName
end

local function GetZoneSettings(zoneId, zoneGroupId)
    if zoneId == L["unknown"] and zoneGroupId == L["unknown"] then
        return
    end

    for _, entry in ipairs(Priv.db.custom) do
        if entry.zoneId == zoneGroupId or entry.zoneId == zoneId then
            return entry
        end
    end
end

function Main.SnapshotDefaults()
    if zoneSettings then
        PrintSnapshotwarning()
    end

    Priv.db.autoDefault = {
        gamma = tonumber(GetCVar("Gamma")),
        brightness = tonumber(GetCVar("Brightness")),
        contrast = tonumber(GetCVar("Contrast")),
    }
end

local function ApplySettings(settings, newState)
    if InCombatLockdown() then
        tinsert(afterCombatQueue, {settings, newState})
        return
    end

    applyingCVars = true
    SetCVar("Gamma", settings.gamma)
    SetCVar("Brightness", settings.brightness)
    SetCVar("Contrast", settings.contrast)
    Priv.db.lastState = newState
    applyingCVars = false
end

local function ApplyDefaults()
    local settings
    if Priv.db.useAutoDefault then
        settings = Priv.db.autoDefault
    else
        settings = Priv.db.default
    end

    ApplySettings(settings, "default")
end

local function SyncSettingWithCVar(cvar, value)
    local key = CVAR_TO_KEY[cvar]
    if zoneSettings then
        zoneSettings[key] = value
    else
        Priv.db.autoDefault[key] = value
    end
end

------------------
-- Events
------------------

local function InitDB()
    local defaultProfile = {
        profile = Config.GetDefaultProfile()
    }

    Priv.AceDB = LibStub("AceDB-3.0"):New("AutoBrightnessDB", defaultProfile, true)
    Priv.db = Priv.AceDB.profile

    Priv.AceDB.RegisterCallback(Priv, "OnNewProfile", "OnNewProfileCreated")
    Priv.AceDB.RegisterCallback(Priv, "OnProfileChanged", "OnProfileChanged")
    Priv.AceDB.RegisterCallback(Priv, "OnProfileCopied", "OnProfileChanged")
    Priv.AceDB.RegisterCallback(Priv, "OnProfileReset", "OnNewProfileCreated")

    if not Priv.db.defaultEntriesAdded then
        Config.AddDefaultEntries()
    end

    Config.RegisterOptions()
end

local function OnLogin()
    Config.SetSelectedEntry()
end

local function OnLogout()
    ApplySettings(localDefaultSettings, "default")
end

function Main.UpdateState()
    wipe(afterCombatQueue)
    local zoneId, zoneGroupId = Main.GetCurrentZoneInfo()
    zoneSettings = GetZoneSettings(zoneId, zoneGroupId)

    if Priv.db.lastState == "default" then
        if zoneSettings then
            ApplySettings(zoneSettings, "custom")
        else
            ApplyDefaults()
        end

    elseif Priv.db.lastState == "custom" then
        if zoneSettings then
            ApplySettings(zoneSettings, "custom")
        else
            ApplyDefaults()
        end

    elseif Priv.db.lastState == nil then
        if not Priv.db.autoDefault then
            Main.SnapshotDefaults()
        end

        if zoneSettings then
            ApplySettings(zoneSettings, "custom")
        else
            Priv.db.lastState = "default"
        end
    end

    UpdateLocalDefaults()
end

function OnZoneChange()
    Main.UpdateState()
end

local function OnCVarChange(cvar, value)
    if TRACKER_CVARS[cvar] and not applyingCVars then
        wipe(afterCombatQueue)
        SyncSettingWithCVar(cvar, value)
        UpdateLocalDefaults()
    end
end

local function OnCombatEnd()
    -- only need to set the latest entry
    for i = #afterCombatQueue, 1, -1 do
        local settings, newState = unpack(afterCombatQueue[i])
        if settings then
            ApplySettings(settings, newState)
            break
        end
    end
    wipe(afterCombatQueue)
end

local function OnAddonLoaded(addOnName)
    if addOnName ~= "AutoBrightness" then return end
    InitDB()
end

------------------
-- Event Handler
------------------

local EVENT_HANDLER = {
    ["ADDON_LOADED"] = OnAddonLoaded,
    ["PLAYER_LOGIN"] = OnLogin,
    ["ZONE_CHANGED_NEW_AREA"] = OnZoneChange,
    ["PLAYER_ENTERING_WORLD"] = OnZoneChange,
    ["PLAYER_REGEN_ENABLED"] = OnCombatEnd,
    ["CVAR_UPDATE"] = OnCVarChange,
    ["PLAYER_LOGOUT"] = OnLogout,
}

function Main.frame:OnEvent(event, ...)
    EVENT_HANDLER[event](...)
end

Main.frame:SetScript("OnEvent", Main.frame.OnEvent)
