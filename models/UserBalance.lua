local UserBalance = {}
UserBalance.__index = UserBalance

local event = require("event")

function UserBalance.new(fileManager)
    local self = setmetatable({}, UserBalance)
    self.fileManager = fileManager
    self.balanceFile = fileManager.config.balanceFilePath
    return self
end

-- Gets a user's balance
-- Returns 0 if the user doesn't exist
function UserBalance:getBalance(username)
    if not username or username == "" then
        return 0
    end
    
    local balances = self.fileManager:readFile(self.balanceFile) or {}
    -- Ensure the value is numeric
    local balance = balances[username] or 0

    -- Always return as number
    return tonumber(balance) or 0
end

-- Updates a user's balance by adding the specified amount
-- The amount can be negative to subtract from the balance
-- Returns the new balance or nil if the operation failed
function UserBalance:updateBalance(username, amount)
    if not username or username == "" then
        return nil
    end
    
    amount = tonumber(amount) or 0
    local balances = self.fileManager:readFile(self.balanceFile) or {}
    
    if not balances[username] then
        balances[username] = 0
    else
        balances[username] = tonumber(balances[username]) or 0
    end
    
    local newBalance = balances[username] + amount
    
    if newBalance < 0 then
        return nil
    end
    
    balances[username] = newBalance
    
    if self.fileManager:writeFile(self.balanceFile, balances) then
        event.push("balance_changed", username, newBalance)
        return newBalance
    else
        return nil
    end
end

-- Checks if a user has enough funds
function UserBalance:hasSufficientFunds(username, amount)
    -- Ensure amount is numeric
    amount = tonumber(amount) or 0
    return self:getBalance(username) >= amount
end

-- Получает топ пользователей по балансу
function UserBalance:getTopUsers(limit)
    limit = limit or 3 -- по умолчанию возвращаем топ-3
    
    -- Получаем все балансы
    local balances = self.fileManager:readFile(self.balanceFile) or {}
    
    local users = {}
    for username, balance in pairs(balances) do
        table.insert(users, {username = username, balance = tonumber(balance) or 0})
    end
    
    table.sort(users, function(a, b) return a.balance > b.balance end)
    
    -- Возвращаем только первые limit записей
    local result = {}
    for i = 1, math.min(limit, #users) do
        table.insert(result, users[i])
    end
    
    return result
end

return UserBalance