local math = require("math")

local Inventory = {}
Inventory.__index = Inventory

function Inventory.new(params)
    local self = setmetatable({}, Inventory)
    self.config = params.config
    self.model = nil
    return self
end

function Inventory:setup(model)
    self.model = model
end

function Inventory:pushItem(itemObject, count)
    if not self.model.interface or not self.model.db then
        return false
    end
    
    local convertedObject = {name = itemObject.id, damage = itemObject.dmg}
    self.model.db.clear(1)
    self.model.interface.store(convertedObject, self.model.db.address, 1)
    
    self.model.interface.setInterfaceConfiguration(1, self.model.db.address, 1, 64)
    
    local drop = 0
    while drop < count do
        local dropcount = self.model.interface.pushItem("UP", 1, math.min(64, count - drop))
        drop = drop + dropcount
        
        if dropcount == 0 then break end
        
        os.sleep(0.1)
    end
    
    self.model.interface.setInterfaceConfiguration(1, self.model.db.address, 1, 0)
    
    self.model.itemStockCache = {}
    
    return drop >= count
end

function Inventory:lookForItemInChest(id, damage)
    if not self.model.crystal then 
        return 0 
    end
    local count = 0
    for slot = 1, self.model.crystal.getInventorySize() do
        local data = self.model.crystal.getAllStacks(0)[slot]
        if data and data.id == id and data.dmg == damage then
            count = count + data.qty
        end
    end
    return count
end

function Inventory:takeItem(itemObject, count)
    if not self.model.crystal then
        return false
    end
    local available = self:lookForItemInChest(itemObject.id, itemObject.dmg)
    if available < count then
        if self.model.errorHandler then
            self.model.errorHandler(string.format(self.config.language.sorry_not_enough_price_mask, count - available, itemObject.displayName))
        end
        return false
    end
    local takeItemsLeft = count
    while takeItemsLeft > 0 do
        for slot = 1, self.model.crystal.getInventorySize() do
            local data = self.model.crystal.getAllStacks(0)[slot]
            if data and data.id == itemObject.id and data.dmg == itemObject.dmg then
                local toTake = math.min(takeItemsLeft, 64)
                takeItemsLeft = takeItemsLeft - self.model.crystal.pushItem("DOWN", slot, toTake)
                if takeItemsLeft == 0 then break end
            end
        end
    end
    self.model.itemStockCache = {}
    return true
end

function Inventory:takeItemFromSlot(itemObject, slot, count)
    if not self.model.crystal then
        return 0
    end

    -- Проверяем, что слот существует и содержит нужные предметы
    local data = self.model.crystal.getAllStacks(0)[slot]
    if not data or data.id ~= itemObject.id or data.dmg ~= itemObject.dmg then
        return 0
    end

    -- Определяем, сколько предметов можно взять из этого слота
    local toTake = math.min(count, data.qty)

    -- Забираем предметы из сундука
    local taken = self.model.crystal.pushItem("DOWN", slot, toTake)

    -- Очищаем кеш после изменения содержимого сундука
    if taken > 0 then
        self.model.itemStockCache = {}
    end

    return taken
end

return Inventory
