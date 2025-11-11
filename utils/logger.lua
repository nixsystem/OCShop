local component = require("component")
local serialization = require("serialization")
local TimeUtils = require("utils/timeutils")
local fs = require("filesystem")

local Logger = {}
local Logger_mt = { __index = Logger }

function Logger.new(logPath, modemPort, userBalance, config, fileManager)
    local self = setmetatable({}, Logger_mt)
    self.logPath = logPath or "/home/shop_logs.txt"
    self.modemPort = modemPort or 1012
    self.modem = component.isAvailable("modem") and component.modem or nil
    self.userBalance = userBalance
    self.timeUtils = TimeUtils.new(config)
    self.fileManager = fileManager
    return self
end

function Logger:logUserOperation(user, itemName, itemCount, priceName, priceCount, type)
    local currentBalance = self.userBalance and self.userBalance:getBalance(user) or nil
    local logEntry = {
        user = user,
        itemName = itemName,
        itemCount = itemCount,
        priceName = priceName,
        priceCount = priceCount,
        time = self:getFormattedTime(),
        type = type,
        userBalance = currentBalance
    }
    
    -- Добавляем лог в файл
    self:appendLogToFile(logEntry)
    
    -- Отправляем лог через модем, если доступен
    if self.modem then
        self.modem.broadcast(self.modemPort, serialization.serialize(logEntry))
    end
    
    return logEntry
end

-- Метод для добавления лога в файл
function Logger:appendLogToFile(logEntry)
    if not self.logPath then return end
    
    -- Если это не операция пользователя, не пишем в файл логов
    if logEntry.type ~= "purchase" and 
       logEntry.type ~= "buy" and 
       logEntry.type ~= "sale" and 
       logEntry.type ~= "topup" then
        return
    end
    
    -- Читаем существующие логи
    local logs = {}
    
    -- Проверяем, существует ли файл
    if fs.exists(self.logPath) then
        local file = io.open(self.logPath, "r")
        if file then
            local content = file:read("*a")
            file:close()
            
            -- Пытаемся десериализовать содержимое
            local success, existingLogs = pcall(serialization.unserialize, content)
            if success and type(existingLogs) == "table" then
                logs = existingLogs
            else
                -- Если файл поврежден, создаем новый массив логов
                logs = {}
            end
        end
    end
    
    -- Добавляем новый лог
    table.insert(logs, logEntry)
    
    -- Записываем обратно в файл
    local file = io.open(self.logPath, "w")
    if file then
        file:write(serialization.serialize(logs))
        file:close()
    end
end

function Logger:getFormattedTime()
    -- Используем модуль TimeUtils для получения правильного времени
    if self.timeUtils then
        return self.timeUtils:formatDateTime()
    else
        -- Запасной метод, если TimeUtils не инициализирован
        local fs = require("filesystem")
        local time = io.open("/tmp/.time", "w")
        time:write()
        time:close()
        os.sleep(0.01)
        local timezone = 3 * 3600 -- По умолчанию UTC+3 (Москва)
        return os.date("%d-%b-%Y %H:%M:%S", fs.lastModified("/tmp/.time") / 1000 + timezone)
    end
end

return Logger
