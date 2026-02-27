local L = LibStub("AceLocale-3.0"):NewLocale("AutoBrightness", "enUS", true)

L["tabName_settings"] = "Settings"
L["chatCommands"] = "Chat Commands:"

L["toggle_autoDefault"] = "Handle defaults automatically"
L["desc_autoDefault"] = "If enabled, your default settings are automatically tracked and restored.|n|n"..
                        "If disabled, the settings below will always be used when you aren't in one of the zones you specified.|n|n"..
                        "You should disable this and set your values manually if you plan on using multiple character-profiles with different settings."

L["gamma"] = "Gamma"
L["brightness"] = "Brightness"
L["contrast"] = "Contrast"

L["header_default"] = "Default Settings"
L["descr_default"] = "The settings to use when you are NOT in one of the zones specified below."
L["header_custom"] = "Custom Settings"
L["descr_custom"] = "The settings to use when you ARE in one of the zones specified below."
L["dropdown_custom"] = "Saved Zones"
L["newEmtry"] = "New Entry"
L["deleteEntry"] = "Delete Entry"
L["entryName"] = "Name of Entry (optional)"
L["zoneID"] = "Zone ID (required)"

L["unknown"] = "Unknown"
L["snapshotwarning"] = "Default Brightness Settings were saved while in a specified zone! "..
                        "If this was unintentional, change them in the Game Options after you leave the zone."