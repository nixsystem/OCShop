local component = require("component")
local serialization = require("serialization")

local AdminController = {}

function AdminController.new(screen)
    local self = setmetatable({}, { __index = AdminController })
    
    self.screen = screen
    self.model = screen.model
    self.shopItems = {}
    self.categories = {}
    
    return self
end

-- Загрузка товаров и категорий
function AdminController:reloadItems()
    self.shopItems = self.model:getAllItems() or {}
    self.categories = self.model:getAllCategoriesWithId() or {}
    
    if self.screen and self.screen.ui then
        self.screen.ui:updateItemList(self.shopItems, self.categories)
    end
end

-- Функция для сканирования первого предмета из сундука
function AdminController:scanFirstItemFromChest()
    -- Предварительно перезагружаем категории, чтобы быть уверенными что у нас актуальный список
    self:reloadItems()
    -- Получаем доступный транспозер или инвентарь
    local transposer = component.isAvailable("transposer") and component.transposer
    local inventory = nil
    
    if not transposer then
        -- Если нет транспозера, попробуем найти другие компоненты инвентаря
        if component.isAvailable("crystal") then
            inventory = component.crystal
        elseif component.isAvailable("me_interface") then
            inventory = component.me_interface
        else
            return nil
        end
    end
    
    -- Пытаемся получить данные о первом слоте
    if transposer then
        -- Проверяем инвентарь с стороны 0 (верх по умолчанию)
        local size = transposer.getInventorySize(0) or 0
        for slot = 1, size do
            local item = transposer.getStackInSlot(0, slot)
            if item and item.name then
                return {
                    id = item.name,
                    dmg = item.damage or 0,
                    displayName = item.label or item.name
                }
            end
        end
    elseif inventory then
        -- Проверяем инвентарь компонента
        local size = inventory.getInventorySize and inventory.getInventorySize() or 0
        if size > 0 then
            for slot = 1, size do
                -- Защита от ошибок при получении данных
                local success, stacks = pcall(function() return inventory.getAllStacks(0) end)
                if success and stacks and stacks[slot] then
                    local item = stacks[slot]
                    if item and item.id then
                        return {
                            id = item.id,
                            dmg = item.dmg or 0,
                            displayName = item.display_name or item.id
                        }
                    end
                end
            end
        end
    end
    
    return nil
end

-- Функция для добавления нового товара
function AdminController:addItem(item)
    -- Проверка обязательных полей
    if not item or not item.id or not item.displayName then
        return false, "Не указаны обязательные поля"
    end
    
    -- Добавляем товар через модель
    local success = self.model:addOrUpdateItem(item)
    
    if success then
        self:reloadItems()
    end
    
    return success
end

-- Функция для удаления товара
function AdminController:removeItem(index)
    if index and self.shopItems[index] then
        local item = self.shopItems[index]
        local success = self.model:removeItem(item)
        
        if success then
            -- Обновляем список товаров
            self:reloadItems()

            return true
        end
        
        return success
    end

    return false
end

-- Получить список всех товаров
function AdminController:getItems()
    return self.shopItems
end

-- Получить список всех категорий
function AdminController:getCategories()
    return self.categories
end

-- Добавить новую категорию
function AdminController:addCategory(category)
    if not category or not category.id or not category.name then
        return false, "Не указаны обязательные поля категории"
    end
    
    local success = self.model:addCategory(category)
    
    if success then
        -- Обновляем список категорий
        self:reloadItems()
    end
    
    return success
end

return AdminController
