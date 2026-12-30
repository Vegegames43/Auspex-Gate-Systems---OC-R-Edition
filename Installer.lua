
-- =========================================
-- AUSPEX GATE SYSTEMS
-- Automatic Installer Launcher
-- =========================================

local shell = require("shell")

local url = "https://raw.githubusercontent.com/Vegegames43/Auspex-Gate-Systems---OC-R-Edition/main/installer.lua"
local path = "/tmp/ags_installer.lua"

print("========================================")
print("       AUSPEX GATE SYSTEMS")
print("          INSTALLER")
print("========================================")
print("")

print("[AGS] Downloading installer...")

local success = shell.execute(
    'wget -f "' .. url .. '" "' .. path .. '"'
)

if not success then
    print("[ERROR] Failed to download installer.")
    print("[INFO] Check your internet connection.")
    return
end

print("[AGS] Download completed.")
print("[AGS] Starting installer...")
print("")

shell.execute("lua " .. path)
