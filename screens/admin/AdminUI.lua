local GUI = require("GUI")
local component = require("component")
local keyboard = require("keyboard")

local AdminUI = {}

function AdminUI.new(screen)
    local self = setmetatable({}, { __index = AdminUI })
    
    self.screen = screen
    self.controller = screen and screen.controller
    self.app = nil
    self.application = nil
    self.config = nil
    
    -- UI components
    self.itemListContainer = nil
    self.itemListContent = nil
    self.scrollBar = nil
    
    return self
end

function AdminUI:initialize()
    -- Обновление ссылок, когда app уже должен быть установлен
    if self.screen then
        self.app = self.screen.app
        if not self.app then
            error("App is not set in screen when initializing AdminUI")
        end
        self.application = self.app.application
        self.config = self.app.config
        
        -- Сохраняем оригинальный обработчик событий приложения
        self.originalApplicationEventHandler = self.application.eventHandler
    else
        error("Screen is not set when initializing AdminUI")
    end
end

function AdminUI:drawInterface()
    -- Получаем необходимые объекты
    local app = self.app
    local application = self.application
    local colors = self.config.colors
    
    if not app or not application then
        error("App or application not available in AdminUI:drawInterface")
        return
    end
    
    -- Очищаем предыдущие элементы
    application:removeChildren()
    
    -- Основная панель фона
    application:addChild(GUI.panel(1, 1, app.screenWidth, app.screenHeight, colors.background))
    
    -- Заголовок
    local titleText = "Редактор товаров магазина"
    application:addChild(GUI.text(math.floor(app.screenWidth / 2 - string.len(titleText) / 2), 2, colors.text, titleText))
    
    -- Кнопка для сканирования предмета
    local scanButton = application:addChild(GUI.button(5, 5, 30, 3, colors.activeButton, colors.text, colors.buttonPressed, colors.text, "Найти предмет в сундуке"))
    
    -- Добавляем информационный текст
    application:addChild(GUI.text(40, 6, 0xAAAAAA, "← Нажмите для добавления нового предмета из сундука"))
    
    -- Создаем контейнер для списка с поддержкой скроллинга
    -- Сначала добавим фиксированный заголовок
    local headerHeight = 3
    local nameWidth = 50
    local idWidth = 50
    local categoryWidth = 30
    local priceWidth = 10
    local buttonWidth = 8
    
    -- Создаем отдельную панель для заголовка, которая не будет скроллиться
    local headerContainer = application:addChild(GUI.container(5, 10, app.screenWidth - 10, headerHeight))
    local headerPanel = headerContainer:addChild(GUI.panel(1, 1, headerContainer.width, headerHeight, 0x444444))
    
    local headerOffset = 2
    headerContainer:addChild(GUI.text(headerOffset, 2, 0xFFFFFF, "Название"))
    headerOffset = headerOffset + nameWidth + 2
    headerContainer:addChild(GUI.text(headerOffset, 2, 0xFFFFFF, "ID"))
    headerOffset = headerOffset + idWidth + 2
    headerContainer:addChild(GUI.text(headerOffset, 2, 0xFFFFFF, "Категория"))
    headerOffset = headerOffset + categoryWidth + 2
    headerContainer:addChild(GUI.text(headerOffset, 2, 0xFFFFFF, "Цена"))
    headerOffset = headerOffset + priceWidth + 2
    headerContainer:addChild(GUI.text(headerOffset, 2, 0xFFFFFF, "Удаление"))
    
    -- Создаем контейнер для списка с поддержкой скроллинга (позиционируем с учетом заголовка)
    self.itemListContainer = application:addChild(GUI.container(5, 10 + headerHeight, app.screenWidth - 10, app.screenHeight - 15 - headerHeight))
    
    -- Добавляем скроллбар
    self.scrollBar = self.itemListContainer:addChild(GUI.scrollBar(
        self.itemListContainer.width - 1,
        1,
        1,
        self.itemListContainer.height,
        0xCCCCCC,
        0x888888,
        0,
        1,
        1,
        1,
        1,
        true
    ))
    
    -- Создаем контейнер для элементов списка, который будет скроллиться
    self.itemListContent = self.itemListContainer:addChild(GUI.container(1, 1, self.itemListContainer.width - 2, 1))
    
    -- Связываем скроллбар с контейнером
    self.scrollBar.onTouch = function()
        if self.scrollBar and self.scrollBar.value and self.itemListContent and self.itemListContainer then
            self.itemListContent.localY = -math.floor(self.scrollBar.value * (self.itemListContent.height - self.itemListContainer.height))
            application:draw()
        end
    end
    
    -- Добавляем поддержку скроллинга колесиком мыши
    -- Убираем обработчик из контейнера, чтобы избежать конфликтов
    self.itemListContainer.eventHandler = nil
    
    -- Регистрируем обработчик событий для всего приложения
    self.adminEventHandler = function(application, object, ...)
        local args = {...}
        
        -- Безопасно получаем тип события
        local eventType = args[1]
        if not eventType then return false end
        
        -- Обрабатываем скролл
        if eventType == "scroll" then
            -- Безопасно извлекаем параметры
            local _, x, y, delta
            if #args >= 5 then
                _ = args[2]  -- Обычно второй параметр - адрес устройства ввода
                x, y, delta = args[3], args[4], args[5]
            end
            
            -- Проверки безопасности
            if not x or not y or not delta then return false end
            if not self.itemListContent or not self.itemListContainer or not self.scrollBar then return false end
            
            -- Проверяем попадание курсора
            if x >= self.itemListContainer.x and 
               x <= self.itemListContainer.x + self.itemListContainer.width and
               y >= self.itemListContainer.y and 
               y <= self.itemListContainer.y + self.itemListContainer.height then
                
                -- Проверяем возможность скроллинга
                if self.itemListContent.height > self.itemListContainer.height then
                    -- Вычисляем новую позицию (скролл вверх = отрицательная delta)
                    local newValue = self.scrollBar.value or 0
                    -- Направление прокрутки (инвертируем для правильного направления)
                    newValue = newValue - delta * 0.1
                    
                    -- Ограничиваем значения в диапазоне 0-1
                    newValue = math.max(0, math.min(1, newValue))
                    
                    -- Применяем новую позицию
                    self.scrollBar.value = newValue
                    self.itemListContent.localY = -math.floor(newValue * (self.itemListContent.height - self.itemListContainer.height))
                    
                    -- Перерисовка
                    application:draw()
                    return true
                end
            end
        end
        
        -- Также пытаемся использовать существующий обработчик для контейнера
        if self.itemListContainer and self.itemListContainer.eventHandler then
            if self.itemListContainer:eventHandler(application, self.itemListContainer, ...) then
                return true
            end
        end
        return false
    end
    
    -- Устанавливаем наш обработчик
    application.eventHandler = self.adminEventHandler

    -- Обработчик кнопки сканирования
    scanButton.onTouch = function()
        -- Пытаемся получить предмет из сундука
        local item = self.controller:scanFirstItemFromChest()
        
        if item then
            -- Добавляем цену по умолчанию, чтобы избежать nil
            item.price = 0
            self:showAddItemDialog(item)
        else
            self:showInfoDialog("Ошибка", "Не удалось найти предмет в сундуке", "OK")
        end
    end
    
    -- Кнопка выхода в магазин (более заметная и информативная)
    local exitButton = application:addChild(GUI.button(
        app.screenWidth - 25,
        app.screenHeight - 5,
        20,
        3,
        colors.red,
        colors.text,
        colors.redPressed,
        colors.text,
        "← Вернуться в магазин"
    ))
    
    exitButton.onTouch = function()
        -- Восстанавливаем оригинальный обработчик событий перед выходом
        if self.originalApplicationEventHandler then
            self.application.eventHandler = self.originalApplicationEventHandler
        end
        self.screen:goToShop()
    end
    
    -- Загружаем список товаров
    self:updateItemList(self.controller:getItems(), self.controller:getCategories())
    
    app:draw()
end

-- Функция обновления списка товаров
function AdminUI:updateItemList(items, categories)
    if not self.itemListContent then
        return
    end
    
    -- Очищаем список
    self.itemListContent:removeChildren()
    
    local rowHeight = 3
    local yPos = 1 -- Начальная позиция для первого элемента
    
    -- Фиксированные ширины колонок
    local nameWidth = 50  
    local idWidth = 50    
    local categoryWidth = 30
    local priceWidth = 10
    local buttonWidth = 8
    
    -- Добавляем предметы
    local evenRowColor = 0x333333
    local oddRowColor = 0x3C3C3C
    
    for index, item in ipairs(items) do
        local rowColor = (index % 2 == 0) and evenRowColor or oddRowColor
        
        -- Создаем панель для строки
        local rowPanel = self.itemListContent:addChild(
            GUI.panel(1, yPos, self.itemListContent.width, rowHeight, rowColor)
        )
        
        -- Получаем имя категории
        local categoryName = "Неизвестно"
        for _, category in ipairs(categories) do
            if category and category.id == item.category then
                categoryName = category.name
                break
            end
        end
        
        local columnOffset = 2
        
        -- Название предмета
        local displayName = item.displayName or "???"
        local nameText = self.itemListContent:addChild(GUI.text(columnOffset, yPos + 1, 0xFFFFFF, displayName))
        
        columnOffset = columnOffset + nameWidth + 2
        
        -- ID предмета
        local displayId = item.id or "???"
        if item.dmg and item.dmg > 0 then
            displayId = displayId .. ":" .. tostring(item.dmg)
        end
        local idText = self.itemListContent:addChild(GUI.text(columnOffset, yPos + 1, 0xCCCCCC, displayId))
        
        columnOffset = columnOffset + idWidth + 2
        
        -- Категория
        local categoryText = self.itemListContent:addChild(GUI.text(columnOffset, yPos + 1, 0xCCCCCC, categoryName))
        
        columnOffset = columnOffset + categoryWidth + 2
        
        -- Цена
        local priceText = tostring(item.price or 0)
        local priceValueText = self.itemListContent:addChild(GUI.text(columnOffset, yPos + 1, 0xFFFF88, priceText))
        
        columnOffset = columnOffset + priceWidth + 2
        
        -- Кнопка удаления
        local currentIndex = index -- сохраняем текущий индекс
        local deleteButton = self.itemListContent:addChild(
            GUI.button(
                columnOffset,
                yPos + 1,
                buttonWidth,
                1,
                0xCC0000,
                0xFFFFFF,
                0x880000,
                0xFFFFFF,
                "Удалить"
            )
        )
        
        deleteButton.onTouch = function()
            self:showConfirmationDialog(
                "Удаление товара", 
                "Вы уверены, что хотите удалить товар " .. displayName .. "?",
                function()
                    self.controller:removeItem(currentIndex)
                end,
                {
                    id = item.id,
                    dmg = item.dmg,
                    categoryName = categoryName,
                    price = item.price
                }
            )
        end
        
        yPos = yPos + rowHeight
    end
    
    -- Устанавливаем высоту контейнера содержимого
    self.itemListContent.height = math.max(yPos, self.itemListContainer.height)
    
    -- Вычисляем максимальную ширину для корректного отображения всех колонок
    local totalWidth = nameWidth + idWidth + categoryWidth + priceWidth + buttonWidth + 10 -- +10 для отступов

    -- Если контент шире видимой области, обновляем ширину
    if totalWidth > self.itemListContainer.width then
        self.itemListContent.width = totalWidth
    end
    
    -- Обновляем скроллбар
    if self.itemListContent.height > self.itemListContainer.height then
        if self.scrollBar then
            self.scrollBar.hidden = false
            self.scrollBar.value = 0 -- Сбрасываем значение при обновлении списка
            if self.scrollBar.setValues then
                self.scrollBar:setValues(0, 0, (self.itemListContent.height - self.itemListContainer.height) / self.itemListContent.height, 0.05, 1)
                self.scrollBar:moveToBack()
            end
            self.itemListContent.localY = 0  -- Сбрасываем позицию контента к началу
        end
    else
        if self.scrollBar then
            self.scrollBar.hidden = true
        end
    end

    -- Обновляем экран
    self.application:draw()
end

-- Функция для создания окна подтверждения
function AdminUI:showConfirmationDialog(title, message, onConfirm, itemInfo)
    local app = self.app
    local application = self.application
    
    -- Создаем затемненный фон для модального окна
    local overlay = application:addChild(GUI.panel(1, 1, app.screenWidth, app.screenHeight, 0x0F0F0F))
    overlay.opacity = 0.5
    
    -- Создаем окно диалога
    local width, height = 80, 20
    local dialog = application:addChild(
        GUI.window(
            math.floor(app.screenWidth / 2 - width / 2),
            math.floor(app.screenHeight / 2 - height / 2),
            width, height
        )
    )
    
    -- Добавляем панель фона для диалога
    dialog:addChild(GUI.panel(1, 1, dialog.width, dialog.height, 0x2D2D2D))
    
    -- Заголовок
    dialog:addChild(GUI.text(3, 2, 0xFFFFFF, title))
    
    -- Сообщение
    dialog:addChild(GUI.text(3, 4, 0xCCCCCC, message))
    
    -- Если есть информация о предмете, отображаем её
    if itemInfo then
        local yPos = 6
        -- ID предмета
        dialog:addChild(GUI.text(3, yPos, 0x888888, "ID:"))
        dialog:addChild(GUI.text(15, yPos, 0xFFFFFF, itemInfo.id))
        yPos = yPos + 1
        
        -- DMG, если есть
        if itemInfo.dmg and itemInfo.dmg > 0 then
            dialog:addChild(GUI.text(3, yPos, 0x888888, "DMG:"))
            dialog:addChild(GUI.text(15, yPos, 0xFFFFFF, tostring(itemInfo.dmg)))
            yPos = yPos + 1
        end
        
        -- Категория
        dialog:addChild(GUI.text(3, yPos, 0x888888, "Категория:"))
        dialog:addChild(GUI.text(15, yPos, 0xFFFFFF, itemInfo.categoryName or "Неизвестно"))
        yPos = yPos + 1
        
        -- Цена
        dialog:addChild(GUI.text(3, yPos, 0x888888, "Цена:"))
        dialog:addChild(GUI.text(15, yPos, 0xFFFF88, tostring(itemInfo.price or 0)))
    end
    
    -- Кнопки
    local cancelButton = dialog:addChild(GUI.button(3, height - 3, 20, 2, 0x444444, 0xCCCCCC, 0x2D2D2D, 0xCCCCCC, "Отмена"))
    local confirmButton = dialog:addChild(GUI.button(width - 23, height - 3, 20, 2, 0xCC0000, 0xFFFFFF, 0x880000, 0xFFFFFF, "Удалить"))
    
    -- Обработчики кнопок
    cancelButton.onTouch = function()
        overlay:remove()
        dialog:remove()
        application:draw(true)
    end
    
    confirmButton.onTouch = function()
        overlay:remove()
        dialog:remove()
        if onConfirm then onConfirm() end
        application:draw(true)
    end
    
    application:draw()
end

-- Функция для создания информационного окна
function AdminUI:showInfoDialog(title, message, buttonText)
    local app = self.app
    local application = self.application
    
    -- Создаем затемненный фон для модального окна
    local overlay = application:addChild(GUI.panel(1, 1, app.screenWidth, app.screenHeight, 0x0F0F0F))
    overlay.opacity = 0.5
    
    -- Создаем окно диалога
    local width, height = 50, 16
    local dialog = application:addChild(
        GUI.window(
            math.floor(app.screenWidth / 2 - width / 2),
            math.floor(app.screenHeight / 2 - height / 2),
            width, height
        )
    )
    
    -- Добавляем панель фона для диалога
    dialog:addChild(GUI.panel(1, 1, dialog.width, dialog.height, 0x2D2D2D))
    
    -- Заголовок
    dialog:addChild(GUI.text(3, 2, 0xFFFFFF, title))
    
    -- Сообщение
    dialog:addChild(GUI.text(3, 6, 0xCCCCCC, message))
    
    -- Кнопка ОК
    local okButton = dialog:addChild(GUI.button(width / 2 - 10, height - 3, 20, 2, 0x336699, 0xFFFFFF, 0x336699, 0xFFFFFF, buttonText or "OK"))
    
    -- Обработчик кнопки
    okButton.onTouch = function()
        overlay:remove()
        dialog:remove()
        application:draw(true)
    end
    
    application:draw()
end

-- Функция для создания диалога добавления товара
function AdminUI:showAddItemDialog(item)
    local app = self.app
    local application = self.application
    
    -- Создаем окно диалога
    local dialog = application:addChild(GUI.window(math.floor(app.screenWidth / 2 - 25), math.floor(app.screenHeight / 2 - 12), 50, 24))
    
    -- Добавляем панель фона
    dialog:addChild(GUI.panel(1, 1, dialog.width, dialog.height, 0x2D2D2D))
    -- Заголовок диалога
    dialog:addChild(GUI.text(3, 2, 0xFFFFFF, "Добавление нового товара"))
    
    -- Информация о предмете
    dialog:addChild(GUI.text(3, 4, 0xCCCCCC, "ID предмета:"))
    local idText = dialog:addChild(GUI.input(20, 4, 27, 1, 0xEEEEEE, 0x555555, 0xAAAAAA, 0xEEEEEE, 0x2D2D2D, item.id or "", "ID предмета"))
    
    dialog:addChild(GUI.text(3, 6, 0xCCCCCC, "DMG:"))
    local dmgText = dialog:addChild(GUI.input(20, 6, 27, 1, 0xEEEEEE, 0x555555, 0xAAAAAA, 0xEEEEEE, 0x2D2D2D, tostring(item.dmg or 0), "DMG предмета"))
    
    dialog:addChild(GUI.text(3, 8, 0xCCCCCC, "Название:"))
    local nameText = dialog:addChild(GUI.input(20, 8, 27, 1, 0xEEEEEE, 0x555555, 0xAAAAAA, 0xEEEEEE, 0x2D2D2D, item.displayName or "", "Название предмета"))
    
    dialog:addChild(GUI.text(3, 10, 0xCCCCCC, "Категория:"))
    
    -- Получаем список категорий
    local categories = self.controller:getCategories()
    
    -- Отладочное сообщение, если категорий нет
    if #categories == 0 then
        -- Если нет категорий, добавляем базовые
        self.screen.model:ensureDefaultCategories()
        -- Получаем обновленный список
        categories = self.controller:getCategories()
        
        if #categories == 0 then
            self:showInfoDialog("Предупреждение", "Не удалось создать категории. Они должны быть созданы вручную.", "OK")
        end
    end
    
    -- Выпадающий список с категориями
    local categoryComboBox = dialog:addChild(GUI.comboBox(20, 10, 27, 1, 0xEEEEEE, 0x2D2D2D, 0x444444, 0x999999))
    
    -- Заполняем список существующими категориями
    local selectedCategoryIndex = 1
    
    -- Сортируем категории по имени для удобства
    table.sort(categories, function(a, b) 
        return a.name and b.name and a.name:lower() < b.name:lower() 
    end)
    
    for i, category in ipairs(categories) do
        if category and category.name then
            categoryComboBox:addItem(category.name)
            -- Проверяем соответствие по id или имени (если id не задан)
            if item.category and (item.category == category.id or item.category == category.name) then
                selectedCategoryIndex = i
            end
        end
    end
    
    -- Добавляем опцию создания новой категории
    categoryComboBox:addItem("-- Создать новую --")
    
    -- Устанавливаем выбранный элемент с проверкой
    if selectedCategoryIndex >= 1 and selectedCategoryIndex <= #categories then
        categoryComboBox.selectedItem = selectedCategoryIndex
    else
        categoryComboBox.selectedItem = 1 -- По умолчанию выбираем первую категорию
    end
    
    -- Поля для новой категории (изначально скрыты)
    dialog:addChild(GUI.text(3, 12, 0xCCCCCC, "Новая категория:"))
    local newCategoryIdInput = dialog:addChild(GUI.input(20, 12, 27, 1, 0xEEEEEE, 0x555555, 0xAAAAAA, 0xEEEEEE, 0x2D2D2D, "", "ID категории"))
    local newCategoryNameInput = dialog:addChild(GUI.input(20, 13, 27, 1, 0xEEEEEE, 0x555555, 0xAAAAAA, 0xEEEEEE, 0x2D2D2D, "", "Имя категории"))
    
    newCategoryIdInput.hidden = true
    newCategoryNameInput.hidden = true
    
    -- Обработчик изменения выбранной категории
    categoryComboBox.onItemSelected = function()
        if categoryComboBox and categoryComboBox.selectedItem then
            if categoryComboBox.selectedItem == categoryComboBox:count() then
                -- Показываем поля для новой категории
                newCategoryIdInput.hidden = false
                newCategoryNameInput.hidden = false
            else
                -- Скрываем поля для новой категории
                newCategoryIdInput.hidden = true
                newCategoryNameInput.hidden = true
            end
            application:draw()
        end
    end
    
    dialog:addChild(GUI.text(3, 15, 0xCCCCCC, "Цена:"))
    local priceText = dialog:addChild(GUI.input(20, 15, 27, 1, 0xEEEEEE, 0x555555, 0xAAAAAA, 0xEEEEEE, 0x2D2D2D, tostring(item.price or 0), "Цена предмета"))
    
    -- Кнопки
    local cancelButton = dialog:addChild(GUI.button(3, 18, 20, 3, 0x444444, 0xCCCCCC, 0x2D2D2D, 0xCCCCCC, "Отмена"))
    local saveButton = dialog:addChild(GUI.button(27, 18, 20, 3, 0x336699, 0xFFFFFF, 0x2D2D2D, 0xFFFFFF, "Сохранить"))
    
    -- Обработчик отмены
    cancelButton.onTouch = function()
        -- Явно удаляем диалог из приложения
        dialog:remove()
        application:draw()
        return true
    end
    
    -- Обработчик сохранения
    saveButton.onTouch = function()
        local categoryId = nil
        
        -- Проверяем, создается ли новая категория
        if categoryComboBox.selectedItem == categoryComboBox:count() then
            -- Создаем новую категорию
            local newCatId = newCategoryIdInput.text
            local newCatName = newCategoryNameInput.text
            
            if newCatId == "" or newCatName == "" then
                self:showInfoDialog("Ошибка", "Необходимо указать ID и имя новой категории", "OK")
                return
            end
            
            -- Проверяем, не существует ли уже такой категории
            for _, cat in ipairs(categories) do
                if cat.id == newCatId or cat.name and cat.name:lower() == newCatName:lower() then
                    self:showInfoDialog("Ошибка", "Категория с таким ID или именем уже существует", "OK")
                    return
                end
            end
            
            -- Добавляем новую категорию
            local success = self.controller:addCategory({id = newCatId, name = newCatName})
            if not success then
                self:showInfoDialog("Ошибка", "Не удалось создать категорию", "OK")
                return
            end
            
            categoryId = newCatId
            -- Обновляем список категорий после добавления новой
            categories = self.controller:getCategories()
        else
            -- Используем существующую категорию
            local selectedIndex = categoryComboBox.selectedItem
            if selectedIndex and selectedIndex >= 1 and selectedIndex <= #categories then
                categoryId = categories[selectedIndex].id
            else
                self:showInfoDialog("Ошибка", "Выберите категорию или создайте новую", "OK")
                return
            end
        end
        
        -- Создаем объект товара
        local newItem = {
            id = idText.text,
            dmg = tonumber(dmgText.text) or 0,
            displayName = nameText.text,
            category = categoryId,
            price = tonumber(priceText.text) or 0
        }
        
        -- Проверка обязательных полей
        if newItem.id == "" or newItem.displayName == "" then
            self:showInfoDialog("Ошибка", "Необходимо заполнить ID и название предмета", "OK")
            return
        end
        
        -- Добавляем товар
        local success = self.controller:addItem(newItem)
        if not success then
            self:showInfoDialog("Ошибка", "Не удалось добавить предмет", "OK")
            return
        end
        
        -- Закрываем диалог
        dialog:remove()
        application:draw()
    end
    
    application:draw()
end

return AdminUI
