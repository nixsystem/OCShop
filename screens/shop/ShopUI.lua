local component = require("component")
local GUI = require("GUI")
local event = require("event")
local ShopItemDialog = require("screens/shop/ShopItemDialog")
local unicode = require("unicode")

local ShopUI = {}
ShopUI.__index = ShopUI

function ShopUI.new(screen)
    local self = setmetatable({}, ShopUI)
    self.screen = screen
    self.app = screen:getApp()
    self.model = screen.model
    self.controller = screen.controller  
    self.config = self.app and self.app.config
    self.isFirstRefreshDone = false
    
    self.itemList = nil
    self.categoryButtons = {}
    self.searchField = nil
    self.currentItemDialog = nil
    self.balanceLabel = nil
    self.balanceValue = nil
    self.adminButton = nil
    self.logsButton = nil
    self.itemOffset = 0 -- Смещение для списка товаров
    self.visibleItemsCount = 36 -- Максимальное количество видимых элементов
    self.scrollBar = nil -- Скроллбар для списка товаров
    self.lastDialogOpenTime = nil
    self.balanceChangedEventId = nil
    
    return self
end

function ShopUI:initialize()
    if not self.screen then
        error("Screen is not set when initializing ShopUI")
    end
    
    if not self.screen.app then
        error("App is not set in screen when initializing ShopUI")
    end
    
    self.app = self.screen.app
    self.application = self.app.application
    
    self.controller = self.screen.controller
    if not self.controller then
        error("Controller is not set when initializing ShopUI")
    end
    self.config = self.app.config
    
    self.userBalance = self.screen.userBalance
    
    -- Добавляем функцию округления для правильного позиционирования скроллбара
    if not math.round then
        math.round = function(num)
            return math.floor(num + 0.5)
        end
    end
end

function ShopUI:drawInterface()
    -- Явно очищаем все ссылки на диалоги перед удалением компонентов
    if self.currentItemDialog then
        self.currentItemDialog.dialog = nil
        self.currentItemDialog = nil
    end
    -- Сбрасываем ссылки на элементы интерфейса
    self.balanceLabel = nil
    self.balanceValue = nil
    self.application:removeChildren()
    
    -- Используем цвета из конфигурации
    local colors = self.config.colors
    
    self.application:addChild(GUI.panel(1, 1, self.app.screenWidth, self.app.screenHeight, colors.background))
    
    local leftPanelWidth = 30
    local mainContentStartX = leftPanelWidth + 1
    
    -- Левая панель для профиля и информации
    local leftPanel = self.application:addChild(GUI.panel(1, 1, leftPanelWidth, self.app.screenHeight, colors.panel))
    
    -- Верхняя часть: профиль
    self:createUserPanel(2, 2, leftPanelWidth - 2, 8)
    
    -- Разделитель между секциями
    local dividerY = 11
    self.application:addChild(GUI.panel(2, dividerY, leftPanelWidth - 2, 1, colors.border))
    
    -- Добавляем панель с топ-пользователями
    local topUsersHeight = 6 -- Высота панели для отображения заголовка + 3 пользователя + отступы
    self:createTopUsersPanel(2, dividerY + 1, leftPanelWidth - 2, topUsersHeight)
    
    -- Разделитель под топ-пользователями
    local topupDividerY = dividerY + topUsersHeight + 1
    self.application:addChild(GUI.panel(2, topupDividerY, leftPanelWidth - 2, 1, colors.border))
    
    -- Вычисляем доступную высоту для панели пополнения
    -- Оставляем место для: кнопок админа/логов (если нужны), отступа между секциями и подписи внизу
    local isAdminAndLoggedIn = self.model:isUserLoggedIn() and self:isAdmin(self.model.currentUser)
    local adminButtons = isAdminAndLoggedIn and 2 or 0  -- 2 кнопки: логи и админ-панель
    local adminButtonGap = isAdminAndLoggedIn and 1 or 0
    local bottomTextHeight = 1
    local availableHeight = self.app.screenHeight - topupDividerY - 1 - adminButtons - adminButtonGap - bottomTextHeight
    -- Нижняя часть: информация о пополнении
    self:createTopupInfoPanel(2, topupDividerY + 1, leftPanelWidth - 2, availableHeight)
    
    -- Вычисляем Y-позицию для кнопок админа (после панели пополнения)
    local buttonsStartY = topupDividerY + 1 + availableHeight
    
    -- Кнопки админа
    if self.model:isUserLoggedIn() and self:isAdmin(self.model.currentUser) then
        -- Добавим небольшой отступ между секцией пополнения и кнопками админа
        buttonsStartY = buttonsStartY + 1
    
        -- Кнопка логов
        self.logsButton = self.application:addChild(GUI.button(
            2,
            buttonsStartY,
            leftPanelWidth - 2,
            1,
            colors.activeButton,
            colors.text,
            colors.buttonPressed,
            colors.text,
            "ИСТОРИЯ ОПЕРАЦИЙ"
        ))
        self.logsButton.onTouch = function()
            -- Действие при нажатии на кнопку логов
            self:showLogsScreen()
        end
        
        -- Кнопка админ-панели (сразу под кнопкой логов)
        self.adminButton = self.application:addChild(GUI.button(
            2,
            buttonsStartY + 1,
            leftPanelWidth - 2,
            1,
            colors.activeButton,
            colors.text,
            colors.buttonPressed,
            colors.text,
            "АДМИН-ПАНЕЛЬ"
        ))
        self.adminButton.onTouch = function()
            -- Действие при нажатии на кнопку админ-панели
            self:showAdminPanel()
        end
    end
    
    -- Логотип или подпись внизу левой панели
    self.application:addChild(GUI.text(
        2,
        self.app.screenHeight - 1,
        colors.secondaryText,
        "Created by Krobys"
    ))
    -- Основная область контента
    local currentY = self:createTitle(mainContentStartX)
    currentY = self:createCategoryButtons(currentY, mainContentStartX)
    currentY = self:createSearchField(currentY + 1, mainContentStartX)
    self:createItemList(currentY + 1, mainContentStartX)
    
    if self.controller and not self.isFirstRefreshDone then
        self.controller:setCategory("all")
        self.itemOffset = 0 -- Сбрасываем смещение
        self.isFirstRefreshDone = true
    end
    
    -- Настраиваем обработчик событий скролла
    local originalEventHandler = self.application.eventHandler
    self.originalEventHandler = originalEventHandler
    
    self.application.eventHandler = function(app, object, ...)
        local args = {...}
        local eventType = args[1]
        
        -- Обрабатываем скролл
        if eventType == "scroll" and #args >= 5 then
            local _, x, y, delta = args[2], args[3], args[4], args[5]
            
            -- Проверяем, что мышь находится над списком
            if x >= self.listX and x < self.listX + self.listWidth - 1 and
               y >= self.listY and y < self.listY + self.listHeight then
                
                -- Проверяем, есть ли у нас более одной страницы элементов
                if self.totalItems > self.visibleItemsCount then
                    -- Инвертируем delta для логичного направления (вниз - вперед, вверх - назад)
                    local direction = delta > 0 and -1 or 1
                    
                    -- Рассчитываем новое смещение
                    local newOffset = self.itemOffset + direction
                    
                    -- Ограничиваем offset в пределах допустимых границ
                    newOffset = math.max(0, math.min(self.totalItems - self.visibleItemsCount, newOffset))
                    
                    -- Если смещение изменилось, обновляем отображение
                    if newOffset ~= self.itemOffset then
                        self.itemOffset = newOffset
                        if self.scrollBar then
                            local maxOffset = math.max(1, self.totalItems - self.visibleItemsCount)
                            self.scrollBar.value = self.itemOffset / maxOffset
                        end
                        self:refreshItems()
                        return true
                    end
                end
            end
        end
        
        -- Вызываем оригинальный обработчик если он есть
        if originalEventHandler then
            return originalEventHandler(app, object, ...)
        end
        
        return false
    end
    
    self:refreshItems()
end

function ShopUI:createUserPanel(x, y, width, height)
    local colors = self.config.colors
    
    -- Заголовок секции
    self.application:addChild(GUI.text(
        x + math.floor(width / 2) - 4,
        y,
        colors.text,
        "ПРОФИЛЬ"
    ))
    
    -- Горизонтальная линия под заголовком
    self.application:addChild(GUI.panel(
        x, 
        y + 1, 
        width, 
        1, 
        colors.border
    ))
    
    local currentUser = self.model.currentUser or "Unknown"
    
    -- Проверяем, вошел ли пользователь
    if self.model:isUserLoggedIn() then
        -- Показываем информацию о пользователе
        self.application:addChild(GUI.text(
            x + 1,
            y + 2,
            colors.secondaryText,
            "Пользователь:"
        ))
        self.application:addChild(GUI.text(
            x + 1,
            y + 3,
            colors.accent,
            currentUser
        ))
        
        local balance = 0
        if self.userBalance then
            balance = self.userBalance:getBalance(currentUser)
        end
        
        -- Сохраним ссылки на элементы баланса
        self.balanceLabel = self.application:addChild(GUI.text(
            x + 1,
            y + 5,
            colors.secondaryText,
            "Баланс: "
        ))
        
        self.balanceValue = self.application:addChild(GUI.text(
            x + 9,
            y + 5,
            colors.accent,
            tostring(balance)
        ))
        
        -- Добавляем метки для идентификации
        self.balanceLabel.balanceElement = true
        self.balanceValue.balanceElement = true
        
        -- Добавляем кнопку выхода с таймером
        local remainingTime = self.model:getRemainingTime()
        self.logoutButton = self.application:addChild(GUI.button(
            x + 1,
            y + height - 2,
            width - 2,
            1,
            colors.activeButton,
            colors.text,
            colors.buttonPressed,
            colors.text,
            "ВЫХОД (" .. remainingTime .. ")"
        ))
        
        self.logoutButton.onTouch = function()
            if self.model then
                self.model:logout()
                self:drawInterface()
            end
        end
    else
        -- Показываем только кнопку входа без информации о пользователе
        self.loginButton = self.application:addChild(GUI.button(
            x + 1,
            y + 3,
            width - 2,
            3,
            0x336699, -- Blue
            colors.text,
            0x244d73,
            colors.text,
            "ВОЙТИ"
        ))
        
        -- Важно! Установка имени для идентификации в обработчике событий
        self.loginButton.name = "loginButton"
        self.loginButton.enabled = true
        
        self.loginButton.onTouch = function(...)
            -- Получаем имя пользователя из 8-го аргумента
            local args = {...}
            local username = args[8]
            
            if username and username ~= "" and username ~= "Unknown" then
                -- Проверяем, если уже есть залогиненный пользователь и текущий пользователь не админ
                if self.model:isUserLoggedIn() and not self:isAdmin(username) then
                    return -- Блокируем вход
                end
                -- Показываем индикатор загрузки
                self.loginButton.text = "ВХОД..."
                self.application:draw()

                -- Выполняем авторизацию с задержкой
                event.timer(0.05, function()
                    -- Авторизуем пользователя
                    local loginSuccess = self.model:login(username)
                    if loginSuccess then
                        -- Сбрасываем состояние после входа
                        if self.controller then
                            self.controller:setCategory("all")
                            self.controller:setSearchTerm("")
                            self.itemOffset = 0
                        end

                        -- Перерисовываем интерфейс
                        self:drawInterface()

                        -- Отложенная загрузка товаров
                        event.timer(0.1, function()
                            self.model:clearItemStockCache() -- Сбрасываем кэш
                            self:refreshItems()              -- Обновляем товары
                        end)
                    else
                        -- Если логин не сработал, возвращаем кнопку в исходное состояние
                        self.loginButton.text = "ВОЙТИ"
                        self.application:draw()
                    end
                end)
            end
        end
    end
end

function ShopUI:createTitle(startX)
    local colors = self.config.colors
    
    local title = self.application:addChild(GUI.text(
        startX + math.floor((self.app.screenWidth - startX) / 2 - string.len(self.config.language.title) / 2),
        2, 
        colors.text, 
        self.config.language.title
    ))
    
    return 4  
end

function ShopUI:createCategoryButtons(currentY, startX)
    local colors = self.config.colors
    local categories = self.model:getAllCategories() 
    
    local x = startX + 1  
    local y = currentY
    local maxWidth = self.app.screenWidth - startX - 2
    local buttonGap = 1
    
    for i, categoryName in ipairs(categories) do
        local buttonText = " " .. categoryName .. " "  -- Добавляем отступы для текста кнопки
        local buttonWidth = unicode.len(buttonText)  -- Используем точную ширину текста
    
        -- Проверяем, хватит ли места в текущей строке
        if x + buttonWidth > maxWidth then
            x = startX + 1
            y = y + 2  -- Компактный отступ между строками кнопок
        end
        
        -- ID категории
        local categoryId = nil
        if i == 1 then
            categoryId = nil -- для "Все категории" используем nil
        else
            categoryId = self.model:getCategoryIdByName(categoryName)
        end
        
        -- Проверяем, выбрана ли эта категория
        local isSelected = (i == 1 and self.model:getSelectedCategory() == nil) or 
                          (i > 1 and self.model:getSelectedCategory() == categoryId)
        
        local button = self.application:addChild(GUI.button(
            x,
            y,
            buttonWidth,
            1,  -- Высота кнопки: 1 строка для компактности
            isSelected and colors.activeButton or colors.inactiveButton,
            colors.text,
            colors.border,
            colors.text,
            buttonText
        ))
        
        button.onTouch = function()
            -- Разрешаем переключать категории даже неавторизованным пользователям
            -- для улучшения пользовательского опыта
            if self.controller then
                if i == 1 then
                    self.controller:setCategory("all")
                else
                    self.controller:setCategory(categoryName)
                end
                
                -- Обновляем только содержимое списка, а не весь интерфейс
                self:refreshItems()
                self:updateCategoryButtonsState()
            end
        end
        
        self.categoryButtons[i == 1 and "all" or categoryName] = button
        
        x = x + buttonWidth + buttonGap
    
        -- Если следующая кнопка не поместится и это не последняя кнопка
        if i < #categories and x + unicode.len(" " .. categories[i+1] .. " ") > maxWidth then
            x = startX + 1
            y = y + 2
        end
    end
    
    return y + 2  -- Уменьшенный отступ после категорий
end

function ShopUI:createSearchField(currentY, startX)
    local colors = self.config.colors
    local searchInputWidth = self.app.screenWidth - startX - 10  -- Уменьшаем ширину поля для размещения кнопки
    
    self.searchField = self.application:addChild(GUI.input(
        startX,
        currentY,
        searchInputWidth,
        1,  -- Уменьшенная высота для компактности
        colors.panel,
        colors.text,
        colors.border,
        colors.panel,
        colors.text,
        self.model:getSearchText() or "",
        self.config.language.search_placeholder
    ))
    
    -- Добавляем кнопку очистки поиска
    local clearButton = self.application:addChild(GUI.button(
        startX + searchInputWidth + 1,
        currentY,
        8, -- Ширина кнопки
        1, -- Высота кнопки
        colors.activeButton,
        colors.text,
        colors.buttonPressed,
        colors.text,
        "Очистить"
    ))

    clearButton.onTouch = function()
        -- Очищаем поле поиска
        self.searchField.text = ""
        -- Сбрасываем поисковый запрос в модели
        if self.controller then
            self.controller:setSearchTerm("")
            -- Обновляем список товаров
            self:refreshItems()
        end
    end
    self.searchField.onInputFinished = function()
        if self.controller then
            self.controller:setSearchTerm(self.searchField.text)
            self:refreshItems()
        end
    end
    -- Отключаем поле поиска для неавторизованных пользователей
    if not self.model:isUserLoggedIn() then
        self.searchField.colors.background = colors.inactiveButton
        self.searchField.colors.text = colors.secondaryText
        self.searchField.colors.placeholderText = 0x777777
        -- На случай если поле активируется, делаем обработчик пустым
        self.searchField.onInputFinished = function() end
    end
    return currentY + 2  -- Компактный отступ после поля поиска
end

function ShopUI:updateCategoryButtonsState()
    local colors = self.config.colors
    local selectedCategory = self.model:getSelectedCategory()
    local selectedCategoryName = nil
    
    if selectedCategory then
        selectedCategoryName = self.model:getCategoryNameById(selectedCategory)
    end
    
    for key, button in pairs(self.categoryButtons) do
        local isSelected = false
        
        if key == "all" then
            isSelected = (selectedCategory == nil)
        else
            isSelected = (key == selectedCategoryName)
        end
        if isSelected then
            button.colors.background = colors.activeButton
        else
            button.colors.background = colors.inactiveButton
        end
    end
    
    self.application:draw()
end

function ShopUI:createItemList(currentY, startX)
    local listWidth = self.app.screenWidth - startX
    local listX = startX
    local listHeight = self.app.screenHeight - currentY - 1
    self.visibleItemsCount = 36 -- Максимальное количество видимых элементов
    
    -- Резервируем место для скроллбара
    local scrollBarWidth = 1
    local contentWidth = listWidth - scrollBarWidth
    
    self.itemList = self.application:addChild(GUI.list(
        listX,
        currentY,
        contentWidth,  
        listHeight,
        1,                   -- Высота каждого элемента
        0,                   -- Отступы между элементами
        self.config.colors.background,   -- Цвет фона (темный)
        self.config.colors.text,         -- Цвет текста
        self.config.colors.border,       -- Альтернативный цвет фона (тоже темный)
        self.config.colors.text,         -- Альтернативный цвет текста
        self.config.colors.activeButton, -- Цвет фона выбранного элемента
        self.config.colors.text,         -- Цвет текста выбранного элемента
        false                -- Не использовать режим смещения
    ))
    
    self.itemList:setAlignment(GUI.ALIGNMENT_HORIZONTAL_LEFT, GUI.ALIGNMENT_VERTICAL_TOP)
    
    -- Текст, который будет отображаться, если нет товаров
    self.noItemsText = self.application:addChild(GUI.text(
        startX + math.floor(contentWidth / 2 - string.len(self.config.language.no_items_found) / 2),
        currentY + math.floor(listHeight / 2),
        self.config.colors.secondaryText,
        self.config.language.no_items_found
    ))
    self.noItemsText.hidden = true
    
    self.columnWidths = {
        name = math.floor(contentWidth * 0.5), 
        stock = math.floor(contentWidth * 0.25),
        price = math.floor(contentWidth * 0.25)
    }
    
    -- Сохраняем информацию о позиции списка для скроллинга
    self.listY = currentY
    self.listHeight = listHeight
    self.listX = listX
    self.listWidth = listWidth
    
    -- Добавляем скроллбар справа от списка
    self.scrollBar = self.application:addChild(GUI.scrollBar(
        listX + contentWidth,  
        currentY,              -- Y позиция (такая же как у списка)
        1,                     -- Ширина (1 символ)
        listHeight,            -- Высота (такая же как у списка)
        self.config.colors.border,      -- Цвет фона
        self.config.colors.activeButton, -- Цвет ползунка
        0,                     -- Минимальное значение
        1,                     -- Максимальное значение (будет обновляться в refreshItems)
        0,                     -- Текущее значение (будет обновляться в refreshItems)
        self.visibleItemsCount / 100,   -- Количество отображаемых значений (настроим динамически)
        0.05,                  -- Шаг прокрутки
        true                   -- Тонкий режим отображения
    ))
    
    -- Обработчик события клика на скроллбар
    self.scrollBar.onTouch = function()
        if self.totalItems > self.visibleItemsCount then
            -- Вычисляем новый offset на основе значения скроллбара с точным вычислением
            local maxOffset = math.max(0, self.totalItems - self.visibleItemsCount)
            local newOffset = math.round(self.scrollBar.value * maxOffset)
            
            -- Применяем новый offset, если он изменился
            if newOffset ~= self.itemOffset then
                self.itemOffset = newOffset
                self:refreshItems()
                return true
            end
        end
        return false
    end
    
    -- Связываем скроллбар с обработчиком события скролла
    self.scrollBar.onScroll = function(_, _, _, delta)
        if self.totalItems > self.visibleItemsCount then
            -- Инвертируем delta для правильного направления скролла
            local direction = delta > 0 and -1 or 1
            
            -- Рассчитываем новое смещение
            local newOffset = self.itemOffset + direction
            
            -- Ограничиваем offset в пределах допустимых границ
            newOffset = math.max(0, math.min(self.totalItems - self.visibleItemsCount, newOffset))
            
            -- Если смещение изменилось, обновляем отображение и скроллбар
            if newOffset ~= self.itemOffset then
                self.itemOffset = newOffset
                
                -- Обновляем значение скроллбара
                local maxOffset = math.max(1, self.totalItems - self.visibleItemsCount)
                self.scrollBar.value = self.itemOffset / maxOffset
                
                self:refreshItems()
                return true
            end
        end
        return false
    end
end

function ShopUI:refreshItems()
    self.itemList:removeChildren()
    
    local unicode = require("unicode")
    local nameWidth = self.columnWidths.name
    local stockWidth = self.columnWidths.stock
    local priceWidth = self.columnWidths.price
    
    local function padRight(str, len)
        local actual = unicode.len(str)
        if actual >= len then
            return str
        end
        return str .. string.rep(" ", len - actual)
    end
    
    local headerText = padRight("  Название", nameWidth) .. 
                       padRight("Количество", stockWidth) .. 
                       padRight("Цена", priceWidth)
    
    local header = self.itemList:addItem(headerText)
    header.color = self.config.colors.text
    header.backgroundColor = self.config.colors.activeButton
    
    header.onTouch = function() return end
    
    if self.controller then
        local items = self.controller:getFilteredItems()
        
        if #items == 0 then
            self.noItemsText.hidden = false
            self.totalItems = 0
        else
            self.noItemsText.hidden = true
            self.totalItems = #items
            
            -- Помещаем смещение в допустимые пределы
            self.itemOffset = math.max(0, math.min(self.itemOffset, self.totalItems - self.visibleItemsCount))
            if self.itemOffset < 0 then self.itemOffset = 0 end
            
            -- Вычисляем конечный индекс для видимых элементов
            local endIndex = math.min(self.itemOffset + self.visibleItemsCount, #items)
            
            -- Добавляем только видимые элементы в список
            for i = self.itemOffset + 1, endIndex do
                local item = items[i]
                self:addItemToList(item)
            end
            
            -- Добавляем индикатор прокрутки, если есть больше элементов, чем помещается
            if self.totalItems > self.visibleItemsCount then
                local scrollInfo = string.format("(%d-%d из %d)", self.itemOffset + 1, 
                                               math.min(self.itemOffset + self.visibleItemsCount, self.totalItems), self.totalItems)
                self.itemList:addItem("").onTouch = function() return end
                local infoItem = self.itemList:addItem(scrollInfo)
                infoItem.color = 0x999999
                infoItem.onTouch = function() return end
            end
        end
        
        -- Обновляем скроллбар
        if self.totalItems > self.visibleItemsCount then
            -- Рассчитываем доли для скроллбара
            local visibleRatio = self.visibleItemsCount / self.totalItems
            local maxOffset = math.max(1, self.totalItems - self.visibleItemsCount)
            local currentValue = self.itemOffset / maxOffset

            -- Показываем скроллбар
            self.scrollBar.hidden = false

            -- Настраиваем параметры скроллбара
            self.scrollBar.maximumValue = 1
            self.scrollBar.value = currentValue
            self.scrollBar.shownValueCount = visibleRatio
        else
            -- Если все элементы помещаются на экране, скрываем скроллбар
            self.scrollBar.hidden = true
        end
        self.application:draw()
    end
end

function ShopUI:addItemToList(item)
    local colors = self.config.colors
    local unicode = require("unicode")
    local function padRight(str, len)
        local actual = unicode.len(str)
        if actual >= len then
            return str
        end
        return str .. string.rep(" ", len - actual)
    end
    
    local displayName = item.displayName or "Unknown Item"
    if unicode.len(displayName) > self.columnWidths.name - 4 then
        displayName = unicode.sub(displayName, 1, self.columnWidths.name - 7) .. "..."
    end
    
    -- Получаем количество в системе
    local meStock = 0
    if self.controller then
        meStock = self.controller:getItemStock(item)
    end
    local stockText = tostring(meStock) .. " шт."
    
    local priceText = tostring(item.price or 0) .. " емов"
    
    local itemText = padRight("  " .. displayName, self.columnWidths.name) .. 
                     padRight(stockText, self.columnWidths.stock) .. 
                     padRight(priceText, self.columnWidths.price)
    
    local itemEntry = self.itemList:addItem(itemText)
    
    if self.itemList.children and #self.itemList.children % 2 == 0 then
        itemEntry.backgroundColor = colors.background  -- Темный фон 1
    else 
        itemEntry.backgroundColor = colors.border      -- Темный фон 2
    end
    
    -- Принудительно устанавливаем цвет текста
    itemEntry.color = colors.text
    
    -- Обработчик клика на строку
    itemEntry.onTouch = function()
        -- Проверяем, что пользователь авторизован
        if self.model:isUserLoggedIn() then
            if self.controller then
                self:showItemDialog(item)
            end
        else
            -- Сообщаем пользователю, что для покупки нужно авторизоваться
            -- (можно реализовать всплывающее сообщение)
        end
    end
end

function ShopUI:showItemDialog(item)
    -- Проверяем, что пользователь авторизован
    if not self.model:isUserLoggedIn() then
        return
    end

    -- Проверяем, открыт ли уже диалог
    if self.currentItemDialog then
        return -- Не открываем новый диалог, если предыдущий еще открыт
    end
    
    -- Проверяем время последнего открытия диалога для предотвращения спама
    local currentTime = require("computer").uptime()
    if self.lastDialogOpenTime and (currentTime - self.lastDialogOpenTime) < 0.5 then
        return -- Игнорируем открытие, если прошло меньше 0.5 секунды
    end
    
    -- Запоминаем время открытия диалога
    self.lastDialogOpenTime = currentTime
    
    -- Создаем новый диалог и сохраняем его
    local itemDialog = ShopItemDialog.new(self.app, item, self.controller, self.config)
    self.currentItemDialog = itemDialog
    
    -- Добавляем обработчик событий когда диалог закрывается
    itemDialog.onClose = function()
        self.currentItemDialog = nil
        self.application:draw(true)
    end
    itemDialog.onTransactionComplete = function()
        self:refreshItems()
    end
    
    itemDialog:show()
end

function ShopUI:updateBalanceDisplay()
    local colors = self.config.colors
    
    -- Получаем актуальный баланс пользователя
    local currentUser = self.model.currentUser or "Unknown"
    local balance = 0
    if self.userBalance then
        balance = self.userBalance:getBalance(currentUser)
    end
    
    -- Если у нас есть сохраненные ссылки на элементы баланса
    if self.balanceValue then
        -- Просто обновляем текст существующего элемента
        self.balanceValue.text = tostring(balance)
    else
        -- Если ссылки нет, то ищем элемент в дереве
        local found = false
        for i = 1, #self.application.children do
            local child = self.application.children[i]
            if child.balanceElement and child.x == 11 and child.y == 5 then
                child.text = tostring(balance)
                found = true
                break
            end
        end

        -- Если не нашли элемент, создаем новый
        if not found then
            -- Удаляем старые элементы баланса, если они есть
            for i = #self.application.children, 1, -1 do
                local child = self.application.children[i]
                if child.y == 5 and child.x >= 3 and child.x <= 20 then
                    child:remove()
                end
            end

            -- Создаем новые элементы
            self.balanceLabel = self.application:addChild(GUI.text(3, 5, colors.secondaryText, "Баланс: "))
            self.balanceValue = self.application:addChild(GUI.text(11, 5, colors.accent, tostring(balance)))

            -- Добавляем метки
            self.balanceLabel.balanceElement = true
            self.balanceValue.balanceElement = true
        end
    end
    
    -- Перерисуем интерфейс
    self.application:draw()
end

function ShopUI:createTopupInfoPanel(x, y, width, height)
    local colors = self.config.colors
    -- Заголовок секции
    self.application:addChild(GUI.text(
        x + math.floor(width / 2) - 11,
        y,
        colors.text,
        "ПОПОЛНЕНИЕ БАЛАНСА"
    ))
    
    -- Горизонтальная линия под заголовком
    self.application:addChild(GUI.panel(
        x, 
        y + 1, 
        width, 
        1, 
        colors.border
    ))

    -- Инструкция
    self.application:addChild(GUI.text(
        x + 1,
        y + 3,
        colors.secondaryText,
        "Положите предметы в сундук"
    ))

    self.application:addChild(GUI.text(
        x + 1,
        y + 4,
        colors.secondaryText,
        "и нажмите кнопку пополнения"
    ))

    -- Доступные предметы для пополнения
    local currencies = self.config.currencies or {}
    local currentY = y + 6

    if #currencies > 0 then
        self.application:addChild(GUI.text(
            x + 1,
            currentY,
            colors.accent,
            "Принимаемые предметы:"
        ))

        currentY = currentY + 1

        for i, currency in ipairs(currencies) do
            if currentY < y + height - 1 then
                local displayName = currency.displayName or "Неизвестный предмет"
                local price = currency.price or 0

                self.application:addChild(GUI.text(
                    x + 1,
                    currentY,
                    colors.text,
                    displayName .. ": " .. price .. " емов"
                ))

                currentY = currentY + 1
            end
        end
    else
        self.application:addChild(GUI.text(
            x + 1,
            currentY,
            colors.text,
            "Валюты не настроены"
        ))
    end
    -- Показываем кнопку пополнения только если пользователь авторизован
    if self.model:isUserLoggedIn() then
        local buttonWidth = width - 2
        local topupButton = self.application:addChild(GUI.button(
            x + 1,
            y + height - 4,
            buttonWidth,
            3,
            0xef9c00, -- orange
            colors.text,
            colors.highlight,
            colors.text,
            "Пополнить баланс"
        ))

        topupButton.onTouch = function()
            if self.controller then
                local result = self.controller:topUpBalance(self.model.currentUser)

                self:updateBalanceDisplay()
            end
        end
    end
end

function ShopUI:isAdmin(username)
    if not username or not self.config or not self.config.admins then
        return false
    end
    
    for _, admin in ipairs(self.config.admins) do
        if admin == username then
            return true
        end
    end
    
    return false
end

function ShopUI:showAdminPanel()
    -- Дополнительная проверка, является ли текущий пользователь админом
    if not self.model:isUserLoggedIn() or not self:isAdmin(self.model.currentUser) then
        -- Если не админ или не залогинен, ничего не делаем
        return
    end

    -- Переходим на экран администратора
    self.app:navigate("admin")
end

function ShopUI:showLogsScreen()
    -- Дополнительная проверка, является ли текущий пользователь админом
    if not self.model:isUserLoggedIn() or not self:isAdmin(self.model.currentUser) then
        -- Если не админ или не залогинен, ничего не делаем
        return
    end

    -- Переходим на экран логов
    self.app:navigate("logs")
end

function ShopUI:updateLoginTimer(remainingTime)
    -- Обновляем таймер на кнопке выхода
    if self.logoutButton and remainingTime then
        self.logoutButton.text = "ВЫХОД (" .. remainingTime .. ")"
        self.application:draw()
    end
end

function ShopUI:createTopUsersPanel(x, y, width, height)
    local colors = self.config.colors
    local topCount = 3
    
    -- Заголовок секции
    self.application:addChild(GUI.text(
        x + math.floor(width / 2) - 8,
        y,
        colors.text,
        "ТОП ПОЛЬЗОВАТЕЛЕЙ"
    ))
    
    -- Линия-разделитель под заголовком
    self.application:addChild(GUI.panel(
        x, 
        y + 1, 
        width, 
        1, 
        colors.border
    ))
    
    -- Создаем контейнер для списка пользователей
    self.topUsersPanel = self.application:addChild(GUI.container(x, y + 2, width, height - 2))
    
    -- Отображаем топ пользователей с небольшой задержкой после инициализации интерфейса
    event.timer(0.1, function() 
        self:updateTopUsersList() 
    end)
    
    -- Регистрируем обработчик событий изменения баланса
    -- Сохраняем ID обработчика для последующей отмены
    self.balanceChangedEventId = event.listen("balance_changed", function()
        -- Обновляем топ пользователей с задержкой, чтобы не тормозить интерфейс
        event.timer(0.1, function() 
            self:updateTopUsersList() 
        end)
    end)
end

function ShopUI:updateTopUsersList(topCount)
    topCount = topCount or 3
    -- Проверяем, что панель для отображения создана
    if not self.topUsersPanel then
        return
    end
    
    local colors = self.config.colors
    
    -- Удаляем все старые записи
    self.topUsersPanel:removeChildren()
    
    -- Получаем топ пользователей
    local topUsers = {}
    if self.userBalance then
        topUsers = self.userBalance:getTopUsers(topCount)
    end

    if #topUsers == 0 then
        -- Если нет данных о балансах, показываем информационное сообщение
        self.topUsersPanel:addChild(GUI.text(
            2, 
            2, 
            colors.secondaryText, 
            "Нет данных о балансах"
        ))
    else
        -- Для каждого пользователя из топ-3 создаем строку
        for i, user in ipairs(topUsers) do
            -- Определяем цвет позиции (золото, серебро, бронза)
            local positionColor
            if i == 1 then
                positionColor = 0xFFD700 -- Золото
            elseif i == 2 then
                positionColor = 0xC0C0C0 -- Серебро
            elseif i == 3 then
                positionColor = 0xCD7F32 -- Бронза
            else
                positionColor = colors.secondaryText
            end
            
            -- Отображаем место в рейтинге
            self.topUsersPanel:addChild(GUI.text(
                2, 
                1 + i, 
                positionColor, 
                tostring(i) .. "."
            ))
            
            -- Отображаем имя пользователя с обрезкой если слишком длинное
            local displayName = user.username
            if unicode.len(displayName) > 12 then
                displayName = unicode.sub(displayName, 1, 10) .. ".."
            end
            
            self.topUsersPanel:addChild(GUI.text(
                5, 
                1 + i, 
                colors.text, 
                displayName
            ))
            
            -- Отображаем баланс с двумя десятичными знаками
            self.topUsersPanel:addChild(GUI.text(
                20, 
                1 + i, 
                colors.accent, 
                string.format("%.2f", user.balance)
            ))
        end
    end
    
    -- Обновляем интерфейс
    self.application:draw()
end

function ShopUI:cleanup()
    local event = require("event")
    
    -- Отменяем слушатель события изменения баланса
    if self.balanceChangedEventId then
        event.cancel(self.balanceChangedEventId)
        self.balanceChangedEventId = nil
    end
end

return ShopUI