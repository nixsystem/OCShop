local ShopController = {}

function ShopController.new(model, fileManager, logger, inventory, config, utils, userBalance)
    local self = setmetatable({}, { __index = ShopController })
    
    self.model = model
    self.fileManager = fileManager
    self.logger = logger
    self.inventory = inventory
    self.config = config
    self.utils = utils
    self.userBalance = userBalance
    self.isProcessingTransaction = false
    
    return self
end

function ShopController:initialize()
    -- Initialize controller
    self:loadCategories()
    self:loadItems()
    -- Инициализируем данные сразу при открытии экрана
    if #self:getFilteredItems() == 0 then
        -- Если нет отфильтрованных элементов, сбросим фильтры категорий
        self.model:selectCategory(nil)

        -- Если всё равно нет элементов, попробуем принудительно перезагрузить
        if #self:getFilteredItems() == 0 then
            self:loadItems(true) -- Принудительная перезагрузка
        end
    end
end

function ShopController:loadItems(forceReload)
    if #self.model:getAllItems() == 0 or forceReload then
        local items = self.fileManager:readFile(self.config.shopItemsPath)
        
        if items then
            -- Clear existing items if reloading
            if forceReload then
                self.model:clearAllItems()
            end
            
            -- Load items directly from file
            for _, item in ipairs(items) do
                self.model:addItem(item)
            end
            
            return true
        else
            return false
        end
    end
    
    return true
end

function ShopController:loadCategories()
    local categoriesData = self.fileManager:readFile(self.config.categoriesPath)
    if categoriesData then
        self.model:loadCategories(categoriesData)
        return true
    end
    return false
end

function ShopController:setCategory(category)
    if not category or category == "all" then
        self.model:selectCategory(nil)
    else
        -- Получаем ID категории по её имени
        local categoryId = self.model:getCategoryIdByName(category)
        -- Если имя категории найдено, используем его ID
        self.model:selectCategory(categoryId)
    end
    
    -- Возвращаем текущую категорию для проверки
    return self.model:getSelectedCategory()
end

function ShopController:setSearchTerm(term)
    self.model:setSearchText(term)
end

function ShopController:getFilteredItems()
    return self.model:getFilteredItems() or {}
end

function ShopController:selectCategory(category)
    -- Process category selection
    local actualCategory = nil
    
    if category == self.config.language.all_categories or category == "Все категории" then
        actualCategory = nil
    else
        -- Получаем ID категории по её имени и устанавливаем в модель
        actualCategory = self.model:getCategoryIdByName(category)
    end
    
    self.model:selectCategory(actualCategory)
    
    return self:getFilteredItems()
end

function ShopController:getAllCategories()
    return self.model:getAllCategories()
end
function ShopController:setSearchText(text)
    self.model:setSearchText(text)
    return self:getFilteredItems()
end

function ShopController:getAllCategories()
    return self.model:getAllCategories()
end

function ShopController:getItemStock(item)
    -- First check cache
    local cachedStock = self.model:getCachedItemStock(item)
    if cachedStock then
        return cachedStock
    end
    
    -- If not in cache, get from inventory
    if not self.model.interface then
        return 0
    end
    
    -- Проверка наличия необходимых полей
    if not item or not item.id then
        return 0
    end
    
    -- Упрощенная версия на основе старого кода
    local currentItemMeCount = 0
    
    -- Безопасный вызов для получения данных из ME
    local status, itemMeRaw = pcall(function()
        return self.model.interface.getItemDetail({id = item.id, dmg = item.dmg or 0})
    end)
    
    if not status then
        return 0
    end
    
    if itemMeRaw then
        local status2, itemMe = pcall(function() return itemMeRaw.all() end)
        
        if status2 and itemMe and itemMe.qty then
            currentItemMeCount = itemMe.qty
        end
    end
    
    -- Store in cache
    self.model:setCachedItemStock(item, currentItemMeCount)
    
    return currentItemMeCount
end

function ShopController:processBalanceTransaction(item, count)
    -- Check if user has enough balance for purchase
    local username = self.model.currentUser
    local totalPrice = tonumber(item.price or 0) * tonumber(count)
    local currentBalance = 0
    
    if not username or username == "" or username == "Unknown" then
        return {
            success = false,
            message = "Неизвестный пользователь",
            color = self.config.colors.red
        }
    end
    
    -- Check ME stock and user balance
    local meStock = self:getItemStock(item)
    
    if meStock < count then
        return {
            success = false,
            message = "Недостаточно товара на складе",
            color = self.config.colors.red
        }
    end
    
    currentBalance = self.userBalance:getBalance(username)
    if currentBalance < totalPrice then
        return {
            success = false,
            message = "Недостаточно средств. Нужно: " .. totalPrice,
            color = self.config.colors.red
        }
    end
    
    -- Subtract from balance
    if not self.userBalance:updateBalance(username, -totalPrice) then
        return {
            success = false,
            message = "Ошибка списания средств",
            color = self.config.colors.red
        }
    end
    
    -- Push items to chest
    if not self.inventory:pushItem(item, count) then
        -- If pushing fails, refund the balance
        self.userBalance:updateBalance(username, totalPrice)
        return {
            success = false,
            message = "Ошибка выдачи предметов",
            color = self.config.colors.red
        }
    end
    
    -- Log transaction
    self.logger:logUserOperation(
        username,
        item.displayName or "Неизвестный предмет",
        count,
        "баланс",
        totalPrice,
        "buy"
    )
    
    -- Clear cache
    self.model:clearItemStockCache()
    
    return {
        success = true,
        message = "Покупка успешно завершена!",
        color = self.config.colors.mainColor
    }
end

function ShopController:processTransaction(buyItem, count, priceItem, isBuy)
    -- Проверяем наличие товара в ME
    local meStock = 0
    
    if isBuy then
        -- При покупке проверяем наличие товара в ME
        meStock = self:getItemStock(buyItem)
        
        if meStock < count then
            return {
                success = false,
                message = self.config.language.not_enough_me or "Недостаточно товара на складе",
                color = self.config.colors.red
            }
        end
    else
        -- При продаже проверяем наличие валюты в ME
        -- Создаем правильную структуру для getItemStock
        local priceItemForCheck = {
            item = {
                id = priceItem.id,
                dmg = priceItem.dmg,
                displayName = priceItem.displayName
            }
        }
        meStock = self:getItemStock(priceItemForCheck)
        
        local priceTotal = count * priceItem.count
        if meStock < priceTotal then
            return {
                success = false,
                message = "Извините, у нас недостаточно для оплаты",
                color = self.config.colors.red
            }
        end
    end
    
    -- Проверяем наличие в сундуке
    local requiredInChest = 0
    local chestItemId = nil
    local chestItemDmg = nil
    
    if isBuy then
        -- При покупке проверяем наличие валюты в сундуке
        requiredInChest = count * priceItem.count
        chestItemId = priceItem.id
        chestItemDmg = priceItem.dmg
    else
        -- При продаже проверяем наличие товара в сундуке
        requiredInChest = count
        chestItemId = buyItem.item.id
        chestItemDmg = buyItem.item.dmg
    end
    
    local chestStock = self.inventory:lookForItemInChest(chestItemId, chestItemDmg)
    
    if chestStock < requiredInChest then
        local errorMsg = ""
        if isBuy then
            errorMsg = string.format(
                self.config.language.not_enough_price_mask or "Недостаточно %s для оплаты (нужно %d, есть %d)",
                priceItem.displayName or "предметов",
                requiredInChest,
                chestStock
            )
        else
            errorMsg = "В сундуке недостаточно товара для продажи"
        end
        
        return {
            success = false,
            message = errorMsg,
            color = self.config.colors.red
        }
    end
    
    -- Обрабатываем транзакцию
    local takeItemObj = isBuy and priceItem or buyItem.item
    local pushItemObj = isBuy and buyItem.item or priceItem
    
    local takeCount = isBuy and (priceItem.count * count) or count
    local pushCount = isBuy and count or (priceItem.count * count)
    
    -- Берем предметы из сундука
    if self.inventory:takeItem(takeItemObj, takeCount) then
        -- Выдаем предметы из ME
        self.inventory:pushItem(pushItemObj, pushCount)
        
        -- Записываем в лог только успешные транзакции
        self.logger:logUserOperation(
            self.model.currentUser,
            buyItem.item.displayName or "Неизвестно",
            count,
            priceItem.displayName or "Неизвестно",
            priceItem.count * count,
            isBuy and "buy" or "sell"
        )
        
        -- Очищаем кеш для обновления данных
        self.model:clearItemStockCache()
        
        return {
            success = true,
            message = isBuy and (self.config.language.thank_buying or "Спасибо за покупку!") 
                        or (self.config.language.thank_selling or "Спасибо за продажу!"),
            color = self.config.colors.mainColor
        }
    else
        return {
            success = false,
            message = "Не удалось обработать транзакцию",
            color = self.config.colors.red
        }
    end
end

function ShopController:topUpBalance(username)
    if not username or username == "" or username == "Unknown" then
        return { success = false }
    end
    
    -- Первая фаза: сканирование и проверка - создаем план изъятия
    local extractionPlan = {}
    local totalEstimatedValue = 0
    
    -- Блокируем обработку других запросов на время операции
    if self.isProcessingTransaction then
        return { 
            success = false, 
            message = "Уже выполняется другая транзакция. Повторите позже." 
        }
    end
    
    self.isProcessingTransaction = true
    
    -- Сначала сканируем сундук и создаем полный план изъятия без фактического изъятия
    for _, currency in ipairs(self.config.currencies) do
        local foundItems = self:scanChestForCurrency(currency)
        if #foundItems > 0 then
            extractionPlan[currency.id .. ":" .. (currency.dmg or 0)] = {
                currency = currency,
                slots = foundItems,
                totalCount = 0
            }
            
            for _, item in ipairs(foundItems) do
                extractionPlan[currency.id .. ":" .. (currency.dmg or 0)].totalCount = 
                    extractionPlan[currency.id .. ":" .. (currency.dmg or 0)].totalCount + item.count
                totalEstimatedValue = totalEstimatedValue + (item.count * tonumber(currency.price or 0))
            end
        end
    end
    
    if totalEstimatedValue <= 0 then
        self.isProcessingTransaction = false
        return { 
            success = false,
            message = "Не найдены валютные предметы в сундуке" 
        }
    end
    
    -- Вторая фаза: выполнение плана изъятия и начисление баланса
    local totalAdded = 0
    local transactionLog = {}
    
    for key, plan in pairs(extractionPlan) do
        local currency = plan.currency
        local successfullyExtracted = 0
        
        -- Забираем предметы из каждого слота, где они были найдены
        for _, slotInfo in ipairs(plan.slots) do
            -- Перепроверяем слот, чтобы убедиться, что предмет не был заменен
            local currentSlot = self:verifySlotContent(slotInfo.slot, currency)
            
            if currentSlot and currentSlot.count > 0 then
                -- Изымаем предметы и сразу проверяем успешность
                local actualCount = self.inventory:takeItemFromSlot(
                    currency, slotInfo.slot, currentSlot.count)
                
                if actualCount > 0 then
                    successfullyExtracted = successfullyExtracted + actualCount
                end
            end
        end
        
        -- Если успешно изъяли какие-то предметы этой валюты
        if successfullyExtracted > 0 then
            local value = tonumber(successfullyExtracted) * tonumber(currency.price or 0)
            
            -- Добавляем запись в лог транзакции
            table.insert(transactionLog, {
                currencyId = currency.id,
                currencyDmg = currency.dmg,
                displayName = currency.displayName,
                count = successfullyExtracted,
                value = value
            })
            
            totalAdded = totalAdded + value
        end
    end
    
    -- Если удалось что-то изъять, начисляем баланс одной транзакцией
    local balanceUpdated = false
    if totalAdded > 0 then
        balanceUpdated = self.userBalance:updateBalance(username, totalAdded) ~= nil
        
        -- Логируем каждую валюту отдельно, но в рамках одной транзакции
        for _, entry in ipairs(transactionLog) do
            self.logger:logUserOperation(
                username,
                "Пополнение баланса",
                entry.count,
                entry.displayName,
                entry.value,
                "topup"
            )
        end
    end
    
    -- Снимаем блокировку
    self.isProcessingTransaction = false
    
    return {
        success = balanceUpdated,
        amount = totalAdded,
        message = balanceUpdated and "Баланс пополнен на " .. totalAdded or "Не удалось пополнить баланс"
    }
end

-- Вспомогательная функция для сканирования сундука в поисках конкретной валюты
function ShopController:scanChestForCurrency(currency)
    if not self.model.crystal then return {} end
    
    local foundItems = {}
    for slot = 1, self.model.crystal.getInventorySize() do
        local data = self.model.crystal.getAllStacks(0)[slot]
        if data and data.id == currency.id and data.dmg == (currency.dmg or 0) then
            table.insert(foundItems, {
                slot = slot,
                count = data.qty
            })
        end
    end
    return foundItems
end

-- Вспомогательная функция для проверки содержимого конкретного слота
function ShopController:verifySlotContent(slot, currency)
    if not self.model.crystal then return nil end
    
    local data = self.model.crystal.getAllStacks(0)[slot]
    if data and data.id == currency.id and data.dmg == (currency.dmg or 0) then
        return {
            slot = slot,
            count = data.qty
        }
    end
    return nil
end

function ShopController:setupInterfaces(interfaceAddress, crystalAddress)
    local component = require("component")
    
    -- Set the interfaces in the model
    if interfaceAddress then
        self.model:setInterface(component.proxy(interfaceAddress))
    end
    
    if crystalAddress then
        self.model:setCrystal(component.proxy(crystalAddress))
    end
    
    -- Set up database
    self.model:setDatabase(component.database)
    
    -- Validate setup
    if not self.model.interface then
        return { success = false, message = "ME интерфейс недоступен" }
    end
    
    if not self.model.crystal then
        return { success = false, message = "Сундук Crystal недоступен" }
    end
    
    if not self.model.db then
        return { success = false, message = "База данных недоступна" }
    end
    
    -- Save configuration
    local success = self.fileManager:writeFile(self.config.configFilePath, {
        { name = "me_interface", address = interfaceAddress },
        { name = "crystal", address = crystalAddress }
    })
    
    if not success then
        return { success = false, message = "Ошибка записи конфигурации" }
    end
    
    return { success = true }
end

function ShopController:loadInterfaces()
    local component = require("component")
    local config = self.fileManager:readFile(self.config.configFilePath)
    
    if not config then
        return false
    end
    
    local interfaceAddress, crystalAddress
    
    for _, value in pairs(config) do
        if value.name == "me_interface" then
            interfaceAddress = value.address
        elseif value.name == "crystal" then
            crystalAddress = value.address
        end
    end
    
    if interfaceAddress and crystalAddress then
        self.model:setInterface(component.proxy(interfaceAddress))
        self.model:setCrystal(component.proxy(crystalAddress))
        self.model:setDatabase(component.database)
        return true
    end
    
    return false
end

return ShopController
