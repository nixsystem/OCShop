local ShopModel = {}

function ShopModel.new()
    local self = setmetatable({}, { __index = ShopModel })
    
    -- Internal state
    self.interface = nil
    self.crystal = nil
    self.db = nil
    self.currentUser = "Unknown"
    self.selectedCategory = nil
    self.selectedCategoryForUI = nil
    self.searchText = ""
    self.allItems = {}
    self.itemStockCache = {}
    self.categories = {}
    self.ui = { 
        itemListWidget = nil, 
        searchInput = nil, 
        noItemsText = nil, 
        selectedItemIndex = nil 
    }
    
    -- Auth state
    self.isLoggedIn = false
    self.logoutTimer = nil
    self.loginTimestamp = nil
    self.autoLogoutTime = 60 -- will be set from config when app reference is available
    
    -- Ссылка на приложение (будет установлена извне)
    self.app = nil
    
    return self
end

function ShopModel:setInterface(interface)
    self.interface = interface
end

function ShopModel:setCrystal(crystal)
    self.crystal = crystal
end

function ShopModel:setDatabase(db)
    self.db = db
end

function ShopModel:setCurrentUser(user)
    local previousUser = self.currentUser
    self.currentUser = user
    -- Reset login state if user changed
    if previousUser ~= user then
        self.isLoggedIn = false
        self.loginTimestamp = nil
        if self.logoutTimer then
            -- Reset logout timer
            self.logoutTimer = nil
        end
    end
end

function ShopModel:selectCategory(category)
    if category == nil or category == "Все категории" then
        self.selectedCategory = nil
        self.selectedCategoryForUI = nil
    else
        self.selectedCategory = category
        self.selectedCategoryForUI = category
    end
    
    -- Clear cache when changing category
    self.itemStockCache = {}
    
    return self.selectedCategory
end

function ShopModel:setSearchText(text)
    self.searchText = text
    return self.searchText
end

function ShopModel:getSelectedCategory()
    return self.selectedCategory
end

function ShopModel:getSelectedCategoryForUI()
    return self.selectedCategoryForUI
end

function ShopModel:getSearchText()
    return self.searchText
end

function ShopModel:clearAllItems()
    self.allItems = {}
    return self.allItems
end

function ShopModel:addItem(item)
    table.insert(self.allItems, item)
end

function ShopModel:getAllItems()
    return self.allItems
end

function ShopModel:getFilteredItems()
    local result = {}
    local trimmedSearch = string.lower(self.searchText or "")
    
    for _, item in ipairs(self.allItems) do
        -- Проверяем корректность формата элемента
        if not item or not item.id or not item.displayName then
            -- Пропускаем некорректные элементы
            goto continue
        end
        
        -- Безопасно получаем имя предмета
        local displayName = item.displayName or ""
        
        -- Проверяем соответствие категории и поисковому запросу
        local categoryMatch = self.selectedCategory == nil or item.category == self.selectedCategory
        local searchMatch = trimmedSearch == "" or string.find(string.lower(displayName), trimmedSearch)
        
        if categoryMatch and searchMatch then
            -- Создаем копию элемента для отображения с понятным названием категории
            local displayItem = {}
            for k, v in pairs(item) do
                displayItem[k] = v
            end
            -- Добавляем поле displayCategory для отображения в UI
            displayItem.displayCategory = self:getCategoryNameById(item.category)
            
            table.insert(result, displayItem)
        end
        
        ::continue::
    end
    
    return result
end

function ShopModel:loadCategories(categoriesFile)
    self.categories = categoriesFile or {}
    return self.categories
end

function ShopModel:ensureDefaultCategories()
    if not self.categories or #self.categories == 0 then
        -- Добавляем хотя бы одну базовую категорию, если нет категорий
        self:addCategory({ id = "general", name = "Основные" })
        self:addCategory({ id = "blocks", name = "Блоки" })
        self:addCategory({ id = "items", name = "Предметы" })
    end
end
function ShopModel:getCategoryById(categoryId)
    for _, category in ipairs(self.categories) do
        if category.id == categoryId then
            return category
        end
    end
    return nil
end

function ShopModel:getCategoryNameById(categoryId)
    local category = self:getCategoryById(categoryId)
    return category and category.name or categoryId
end

function ShopModel:getAllCategories()
    local categories = {"Все категории"}
    
    for _, category in ipairs(self.categories) do
        table.insert(categories, category.name)
    end
    
    return categories
end

function ShopModel:getAllCategoriesWithId()
    return self.categories
end
function ShopModel:getCategories()
    -- Skip the "All categories" entry for UI that adds it separately
    local categories = {}
    
    for _, category in ipairs(self.categories) do
        table.insert(categories, category.name)
    end
    
    return categories
end

function ShopModel:getCategoryIdByName(name)
    for _, category in ipairs(self.categories) do
        if category.name == name then
            return category.id
        end
    end
    return nil
end

function ShopModel:getCachedItemStock(item)
    if not item or not item.id then
        return 0
    end
    local cacheKey = item.id
    if item.dmg then
        cacheKey = cacheKey .. ":" .. item.dmg
    end
    return self.itemStockCache[cacheKey]
end

function ShopModel:setCachedItemStock(item, qty)
    if not item or not item.id then
        return
    end
    local cacheKey = item.id
    if item.dmg then
        cacheKey = cacheKey .. ":" .. item.dmg
    end
    self.itemStockCache[cacheKey] = qty
end

function ShopModel:clearItemStockCache()
    self.itemStockCache = {}
end

-- Login functions
function ShopModel:login(username)
    local computer = require("computer")
    
    -- Проверка валидности имени пользователя
    if not username or username == "" or username == "Unknown" then
        return false
    end
    
    self.currentUser = username
    self.isLoggedIn = true
    self.loginTimestamp = computer.uptime()
    
    -- Use config value for auto logout if available
    if self.app and self.app.config and self.app.config.autoLogoutTime then
        self.autoLogoutTime = self.app.config.autoLogoutTime
    end
    
    return true
end

function ShopModel:logout()
    -- Запоминаем имя пользователя для логирования
    local prevUser = self.currentUser
    
    -- Сбрасываем состояние
    self.isLoggedIn = false
    self.loginTimestamp = nil
    self.currentUser = "Unknown"
    if self.logoutTimer then
        self.logoutTimer = nil
    end
    
    return true
end

function ShopModel:isUserLoggedIn()
    return self.isLoggedIn
end

function ShopModel:updateLoginTimer()
    -- Безопасное обновление таймера
    if self.isLoggedIn and self.loginTimestamp then
        local computer = require("computer")
        self.loginTimestamp = computer.uptime()
        return true
    end
    return false
end

function ShopModel:getRemainingTime()
    if not self.isLoggedIn or not self.loginTimestamp then
        return 0
    end
    
    local computer = require("computer")
    local elapsed = computer.uptime() - self.loginTimestamp
    local remaining = self.autoLogoutTime - elapsed
    
    if remaining <= 0 then
        -- Auto logout
        self:logout()
        return 0
    end
    
    local math = require("math")
    return math.floor(remaining)
end

-- МЕТОДЫ ДЛЯ АДМИН-ПАНЕЛИ

-- Добавление или обновление товара
function ShopModel:addOrUpdateItem(item)
    if not item or not item.id or not item.displayName then
        return false
    end

    -- Проверяем, есть ли уже такой товар
    for i, existingItem in ipairs(self.allItems) do
        if existingItem.id == item.id and existingItem.dmg == item.dmg then
            -- Обновляем существующий товар
            self.allItems[i] = item
            self:saveItemsToFile()
            return true
        end
    end

    -- Добавляем новый товар
    table.insert(self.allItems, item)
    self:saveItemsToFile()
    return true
end

-- Удаление товара
function ShopModel:removeItem(item)
    if not item or not item.id then
        return false
    end

    for i, existingItem in ipairs(self.allItems) do
        if existingItem.id == item.id and existingItem.dmg == item.dmg then
            table.remove(self.allItems, i)
            self:saveItemsToFile()
            return true
        end
    end

    return false
end

-- Добавление категории
function ShopModel:addCategory(category)
    if not category or not category.id or not category.name then
        return false
    end

    -- Проверяем, есть ли уже такая категория
    for _, existingCategory in ipairs(self.categories) do
        if existingCategory.id == category.id then
            return false
        end
    end

    table.insert(self.categories, category)
    self:saveCategoryToFile()
    return true
end

-- Сохранение товаров в файл
function ShopModel:saveItemsToFile()
    local serialization = require("serialization")
    local fileManager = nil

    -- Получаем доступ к fileManager через app
    if self.app and self.app.fileManager then
        fileManager = self.app.fileManager
        
        -- Используем путь из конфигурации приложения
        local config = self.app.config
        if fileManager and config and config.shopItemsPath then
            local success = fileManager:writeFile(config.shopItemsPath, self.allItems)
            if success then
                return true
            end
        end
    end
    
    -- Fallback: прямая запись в файл
    local fallbackPath = "/home/shopItems.txt" -- Используем абсолютный путь как fallback
    local file = io.open(fallbackPath, "w")
    if file then
        file:write(serialization.serialize(self.allItems))
        file:close()
        return true
    end

    return false
end

-- Сохранение категорий в файл
function ShopModel:saveCategoryToFile()
    local serialization = require("serialization")
    local fileManager = nil

    -- Получаем доступ к fileManager через app
    if self.app and self.app.fileManager then
        fileManager = self.app.fileManager
        
        -- Используем путь из конфигурации приложения
        local config = self.app.config
        if fileManager and config and config.categoriesPath then
            local success = fileManager:writeFile(config.categoriesPath, self.categories)
            if success then
                return true
            end
        end
    end
    -- Fallback: прямая запись в файл
    local fallbackPath = "/home/categories.txt" -- Используем абсолютный путь как fallback
    local file = io.open(fallbackPath, "w")
    if file then
        file:write(serialization.serialize(self.categories))
        file:close()
        return true
    end

    return false
end

return ShopModel
