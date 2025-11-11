local fs = require("filesystem")
local serialization = require("serialization")
local io = io

local FileManager = {}
FileManager.__index = FileManager

function FileManager.new(config)
    local self = setmetatable({}, FileManager)
    self.config = config
    return self
end

function FileManager:readFile(path)
    if not fs.exists(path) then
        return nil
    end
    local file = io.open(path, "r")
    if not file then
        return nil
    end
    local content = file:read("*a")
    file:close()
    local success, result = pcall(serialization.unserialize, content)
    if not success then
        return nil
    end
    return result
end

function FileManager:writeFile(path, data)
    local file = io.open(path, "w")
    if not file then
        return false
    end
    local serialized = serialization.serialize(data)
    file:write(serialized)
    file:close()
    return true
end

return FileManager
