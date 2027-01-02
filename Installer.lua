--[[
  Auspex Gate Systems - OC:R Edition
  Installer v1.1.2
  Maintained by Vegegames43

  Usage:
    install       -> installs the files of the latest GitHub release
    install -d    -> installs the development branch ("dev")
]]

local component = require("component")
local serialization = require("serialization")
local filesystem = require("filesystem")
local shell = require("shell")
local term = require("term")

local internet = nil
local hasInternet = component.isAvailable("internet")
if hasInternet then internet = require("internet") end

local args, opts = shell.parse(...)

-- Repository configuration
local REPOSITORY = "Vegegames43/Auspex-Gate-Systems---OC-R-Edition"
-- Each file must be attached to the release on its own (not inside a zip).
-- GitHub's "latest" link always points to the newest non pre-release.
local BRANCH = opts.d and "dev" or "latest release"
local BASE_URL = opts.d
  and "https://raw.githubusercontent.com/" .. REPOSITORY .. "/dev"
  or "https://github.com/" .. REPOSITORY .. "/releases/latest/download"
local RELEASE_VERSIONS_FILE = "/ags/releaseVersions.ff"

local function fail(message)
  io.stderr:write("\n[AGS Installer] " .. tostring(message) .. "\n")
  os.exit(false)
end

local function onlineCheck()
  if not hasInternet then
    fail("No internet connection detected. Please install an Internet Card.")
  end
end

local function createInstallDirectory()
  if not filesystem.isDirectory("/ags") then
    print('Creating "/ags" directory...')
    local success, reason = filesystem.makeDirectory("/ags")
    if not success and not filesystem.isDirectory("/ags") then
      fail('Could not create "/ags": ' .. tostring(reason))
    end
  end
end

local function checkForExistingInstall()
  if filesystem.exists("/ags/AuspexGateSystems.lua") then
    print([[An existing installation of Auspex Gate Systems was found.
Would you like to reinstall/update it?]])
    term.setCursorBlink(true)
    io.write("Yes/No: ")
    local answer = io.read("*l") or ""
    term.setCursorBlink(false)
    if answer:lower():sub(1, 1) ~= "y" then
      print("Installation cancelled.")
      os.exit(true)
    end
  end
end

local function ensureParentDirectory(fileName)
  local parent = filesystem.path(fileName)
  if parent and parent ~= "" and not filesystem.isDirectory(parent) then
    local success, reason = filesystem.makeDirectory(parent)
    if not success and not filesystem.isDirectory(parent) then
      fail("Could not create directory " .. parent .. ": " .. tostring(reason))
    end
  end
end

-- optional: a file missing from the repository is skipped instead of aborting
local function downloadFile(fileName, optional)
  local url = BASE_URL .. (fileName:gsub("^/ags", ""))
  print("Downloading " .. fileName .. "...")

  local response, reason = internet.request(url)
  if not response then
    if optional then print("  not available, skipped") return end
    fail("Download request failed for " .. fileName .. ": " .. tostring(reason))
  end

  ensureParentDirectory(fileName)
  local output, openError = io.open(fileName, "wb")
  if not output then
    fail("Cannot write " .. fileName .. ": " .. tostring(openError))
  end

  local ok, downloadError = pcall(function()
    for chunk in response do
      output:write(chunk)
    end
  end)
  output:close()

  if not ok then
    filesystem.remove(fileName)
    if optional then print("  not available, skipped") return end
    fail("Error while downloading " .. fileName .. ": " .. tostring(downloadError))
  end
end

local function downloadManifestedFiles(program)
  if type(program) ~= "table" or type(program.manifest) ~= "table" then
    fail("Invalid manifest entry received from releaseVersions.ff")
  end
  for _, fileName in ipairs(program.manifest) do
    if type(fileName) ~= "string" or fileName:sub(1, 1) ~= "/" then
      fail("Invalid file path in manifest: " .. tostring(fileName))
    end
    downloadFile(fileName)
  end
end

local function downloadNeededFiles()
  print("\nDownloading release manifest...")
  downloadFile(RELEASE_VERSIONS_FILE)

  local manifestFile, reason = io.open(RELEASE_VERSIONS_FILE, "r")
  if not manifestFile then
    fail("Cannot open release manifest: " .. tostring(reason))
  end
  local manifestText = manifestFile:read("*a")
  manifestFile:close()

  local ok, releaseVersions = pcall(serialization.unserialize, manifestText)
  if not ok or type(releaseVersions) ~= "table" then
    fail("releaseVersions.ff is not a valid serialization file.")
  end
  if type(releaseVersions.launcher) ~= "table" then
    fail("The manifest does not contain a launcher entry.")
  end

  downloadManifestedFiles(releaseVersions.launcher)
  downloadManifestedFiles(releaseVersions.dialer)
  if opts.d then releaseVersions.launcher.dev = true releaseVersions.dialer.dev = true end
  downloadFile("/ags/RELEASE_NOTES.md", true)
  downloadFile("/ags/UPDATE_REPORT.md", true)

  local installedFile, writeError = io.open("/ags/installedVersions.ff", "w")
  if not installedFile then
    fail("Cannot save installed version information: " .. tostring(writeError))
  end
  installedFile:write(serialization.serialize(releaseVersions))
  installedFile:close()

  return releaseVersions
end

local function createSystemShortcut()
  local shortcut = [[
local shell = require("shell")
local filesystem = require("filesystem")

local args, opts = shell.parse(...)

if filesystem.exists("/ags/AuspexGateSystems.lua") then
  local options = "-"
  for key, value in pairs(opts) do
    options = options .. tostring(key)
  end
  shell.execute("/ags/AuspexGateSystems.lua " .. options)
else
  io.stderr:write("Auspex Gate Systems is not correctly installed.\n")
end
]]
  local file, reason = io.open("/bin/ags.lua", "w")
  if not file then fail("Cannot create /bin/ags.lua: " .. tostring(reason)) end
  file:write(shortcut)
  file:close()
end

-- Main installer
onlineCheck()
print("\nAuspex Gate Systems - OC:R Edition")
print("Repository: " .. REPOSITORY)
print("Source: " .. BRANCH)
createInstallDirectory()
checkForExistingInstall()

local releaseVersions = downloadNeededFiles()
createSystemShortcut()

-- Logo (on wide screens) followed by the release history, one page at a time
local function showHistory(history)
  local width, height = require("component").gpu.getViewport()
  local used = 0
  local logo = width >= 160 and io.open("/ags/AuspexLogo.ff", "r")
  if logo then
    term.clear()
    for line in logo:lines() do
      print((line:gsub("\r", "")))
      used = used + 1
    end
    logo:close()
  end
  local function line(text)
    if used >= height - 2 then
      io.write("-- Enter: more, q: skip -- ")
      local answer = io.read("*l")
      if not answer or answer:lower():sub(1, 1) == "q" then return false end
      used = 0
    end
    print(text)
    used = used + 1
    return true
  end
  for _, release in ipairs(history or {}) do
    if not line(release.ver) then return end
    for _, note in ipairs(release.note or {}) do
      if not line("  - " .. note) then return end
    end
  end
end

showHistory(releaseVersions.history)

print([[\nInstallation complete!
Run 'ags' to start Auspex Gate Systems.
]])
