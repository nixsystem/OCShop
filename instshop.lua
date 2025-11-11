local fs = require("filesystem")
local shell = require("shell")
local internet = require("internet")
local json = require("json")


local token = ""
local owner = "Krobys"
local repo = "minecraft_shop"
local branch = "master"


local files = {
  { "main.lua",             "/home/main.lua" },
  { "config.lua",           "/home/config.lua" },
  { "shopItems.txt",           "/home/shopItems.txt" },
  { "categories.txt",           "/home/categories.txt" },
  { "app/App.lua",          "/home/app/App.lua" },
  { "models/Inventory.lua", "/home/models/Inventory.lua" },
  { "models/ShopModel.lua", "/home/models/ShopModel.lua" },
  { "models/UserBalance.lua", "/home/models/UserBalance.lua" },
  { "screens/Screen.lua",   "/home/screens/Screen.lua" },
  { "screens/admin/AdminController.lua", "/home/screens/admin/AdminController.lua" },
  { "screens/admin/AdminScreen.lua",     "/home/screens/admin/AdminScreen.lua" },
  { "screens/admin/AdminUI.lua",         "/home/screens/admin/AdminUI.lua" },
  { "screens/logs/LogsController.lua",   "/home/screens/logs/LogsController.lua" },
  { "screens/logs/LogsScreen.lua",       "/home/screens/logs/LogsScreen.lua" },
  { "screens/logs/LogsUI.lua",           "/home/screens/logs/LogsUI.lua" },
  { "screens/setup/SetupController.lua", "/home/screens/setup/SetupController.lua" },
  { "screens/setup/SetupScreen.lua",     "/home/screens/setup/SetupScreen.lua" },
  { "screens/setup/SetupUI.lua",         "/home/screens/setup/SetupUI.lua" },
  { "screens/shop/ShopController.lua",   "/home/screens/shop/ShopController.lua" },
  { "screens/shop/ShopItemDialog.lua",   "/home/screens/shop/ShopItemDialog.lua" },
  { "screens/shop/ShopScreen.lua",       "/home/screens/shop/ShopScreen.lua" },
  { "screens/shop/ShopUI.lua",           "/home/screens/shop/ShopUI.lua" },
  { "utils/file_manager.lua", "/home/utils/file_manager.lua" },
  { "utils/logger.lua",       "/home/utils/logger.lua" },
  { "utils/timeutils.lua",    "/home/utils/timeutils.lua" },
  { "utils/utils.lua",        "/home/utils/utils.lua" },
}


local function download(path, localPath)
  local url = string.format(
    "https://api.github.com/repos/%s/%s/contents/%s?ref=%s",
    owner, repo, path, branch
  )
  local req = internet.request(url, nil, {
    ["Authorization"] = "token " .. token,
    ["User-Agent"] = "OC-Downloader"
  })


  if not req then error("Request failed: " .. url) end


  local result = ""
  for chunk in req do
    result = result .. chunk
  end


  local parsed = json.decode(result)
  if not parsed or not parsed.content then
    error("Bad response: " .. url)
  end


  local decoded = require("component").data.decode64(parsed.content)
  local f = io.open(localPath, "w")
  f:write(decoded)
  f:close()
end


for _, file in ipairs(files) do
  local fullPath = shell.resolve(file[2])
  fs.makeDirectory(fullPath:match("(.*/)[^/]+$"))
  download(file[1], fullPath)
  print("Downloaded: " .. file[1])
end


print("Done.")