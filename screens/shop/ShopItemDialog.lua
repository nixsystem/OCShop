local GUI = require("GUI")
local unicode = require("unicode")

local ShopItemDialog = {}
ShopItemDialog.__index = ShopItemDialog

function ShopItemDialog.new(app, item, controller, config)
    local self = setmetatable({}, ShopItemDialog)
    
    self.app = app
    self.application = app.application
    self.item = item
    self.controller = controller
    self.config = config
    self.dialog = nil
    self.isClosing = false
    
    return self
end

function ShopItemDialog:show()
    -- Если есть старый диалог, гарантированно удаляем его
    self:close()
    
    local screenWidth = self.app.screenWidth
    local screenHeight = self.app.screenHeight
    
    self.dialog = self.application:addChild(GUI.titledWindow(
        math.floor(screenWidth * 0.1),
        math.floor(screenHeight * 0.1),
        math.floor(screenWidth * 0.8),
        math.floor(screenHeight * 0.8),
        self.item.displayName,
        true
    ))
    
    local currentY = 5
    
    local currentBuyCount = 1
    
    local presentItemMeCount = 0
    if self.controller then
        presentItemMeCount = self.controller:getItemStock(self.item)
    end
    
    local presentMeText = "Доступно: " .. presentItemMeCount .. " шт"
    self.dialog:addChild(GUI.text(
        math.floor(self.dialog.width / 2 - unicode.len(presentMeText) / 2),
        currentY,
        self.config.colors.black,
        presentMeText
    ))
    
    currentY = currentY + 2
    
    -- Отображаем текущую цену товара
    local priceText = "Цена: " .. tostring(self.item.price) .. " за шт."
    self.dialog:addChild(GUI.text(
        math.floor(self.dialog.width / 2 - unicode.len(priceText) / 2),
        currentY,
        self.config.colors.black,
        priceText
    ))
    currentY = currentY + 2
    
    -- Отображаем текущий баланс пользователя
    local currentUserBalance = 0
    if self.controller and self.controller.userBalance then
        local username = self.controller.model.currentUser or "Unknown"
        currentUserBalance = self.controller.userBalance:getBalance(username)
    end
    
    local balanceText = "Ваш баланс: " .. tostring(currentUserBalance)
    self.dialog:addChild(GUI.text(
        math.floor(self.dialog.width / 2 - unicode.len(balanceText) / 2),
        currentY,
        self.config.colors.black,
        balanceText
    ))
    currentY = currentY + 4
    
    local countY = self.dialog.height - 8
    local countTextX = math.floor(self.dialog.width / 2 - unicode.len(tostring(currentBuyCount)) / 2)
    local countText = self.dialog:addChild(GUI.text(
        countTextX,
        countY,
        self.config.colors.black,
        tostring(currentBuyCount)
    ))
    
    local totalPriceText
    local totalPrice = self.item.price * currentBuyCount
    local totalPriceStr = "Итого: " .. tostring(totalPrice)
    
    totalPriceText = self.dialog:addChild(GUI.text(
        math.floor(self.dialog.width / 2 - unicode.len(totalPriceStr) / 2),
        self.dialog.height - 6,
        self.config.colors.black,
        totalPriceStr
    ))
    
    local function updateDisplayPrice()
        if not self.dialog or not self.dialog.children or self.isClosing then
            return
        end
        
        countText.text = tostring(currentBuyCount)
        countText.localX = math.floor(self.dialog.width / 2 - unicode.len(countText.text) / 2)
        
        totalPrice = self.item.price * currentBuyCount
        totalPriceStr = "Итого: " .. tostring(totalPrice)
        totalPriceText.text = totalPriceStr
        totalPriceText.localX = math.floor(self.dialog.width / 2 - unicode.len(totalPriceStr) / 2)
        
        if self.application then
            self.application:draw()
        end
    end
    
    local function changeCurrentBuyCount(changeValue)
        if not self.dialog or not self.dialog.children or self.isClosing then
            return
        end
        
        local newCount = currentBuyCount + changeValue
        
        -- Ограничиваем значение в диапазоне от 1 до 1152
        if newCount > 0 then
            if newCount > 1152 then
                currentBuyCount = 1152
            else
                currentBuyCount = newCount
            end
        else
            currentBuyCount = 1
        end
        
        updateDisplayPrice()
    end
    
    local infoTextWindow = self.dialog:addChild(GUI.text(1, countY - 4, self.config.colors.black, ""))
    
    self.dialog:addChild(GUI.button(
        countTextX - 7, countY - 1, 5, 3,
        self.config.colors.mainColor, self.config.colors.white,
        self.config.colors.mainColorPressed, self.config.colors.white,
        "-1"
    )).onTouch = function()
        if self.isClosing then return end
        changeCurrentBuyCount(-1)
    end
    
    self.dialog:addChild(GUI.button(
        countTextX - 13, countY - 1, 5, 3,
        self.config.colors.mainColor, self.config.colors.white,
        self.config.colors.mainColorPressed, self.config.colors.white,
        "-5"
    )).onTouch = function()
        if self.isClosing then return end
        changeCurrentBuyCount(-5)
    end
    
    self.dialog:addChild(GUI.button(
        countTextX - 19, countY - 1, 5, 3,
        self.config.colors.mainColor, self.config.colors.white,
        self.config.colors.mainColorPressed, self.config.colors.white,
        "-10"
    )).onTouch = function()
        if self.isClosing then return end
        changeCurrentBuyCount(-10)
    end
    
    self.dialog:addChild(GUI.button(
        countTextX - 25, countY - 1, 5, 3,
        self.config.colors.mainColor, self.config.colors.white,
        self.config.colors.mainColorPressed, self.config.colors.white,
        "-64"
    )).onTouch = function()
        if self.isClosing then return end
        changeCurrentBuyCount(-64)
    end
    
    self.dialog:addChild(GUI.button(
        countTextX + 3, countY - 1, 5, 3,
        self.config.colors.mainColor, self.config.colors.white,
        self.config.colors.mainColorPressed, self.config.colors.white,
        "+1"
    )).onTouch = function()
        if self.isClosing then return end
        changeCurrentBuyCount(1)
    end
    
    self.dialog:addChild(GUI.button(
        countTextX + 9, countY - 1, 5, 3,
        self.config.colors.mainColor, self.config.colors.white,
        self.config.colors.mainColorPressed, self.config.colors.white,
        "+5"
    )).onTouch = function()
        if self.isClosing then return end
        changeCurrentBuyCount(5)
    end
    
    self.dialog:addChild(GUI.button(
        countTextX + 15, countY - 1, 5, 3,
        self.config.colors.mainColor, self.config.colors.white,
        self.config.colors.mainColorPressed, self.config.colors.white,
        "+10"
    )).onTouch = function()
        if self.isClosing then return end
        changeCurrentBuyCount(10)
    end
    
    self.dialog:addChild(GUI.button(
        countTextX + 21, countY - 1, 5, 3,
        self.config.colors.mainColor, self.config.colors.white,
        self.config.colors.mainColorPressed, self.config.colors.white,
        "+64"
    )).onTouch = function()
        if self.isClosing then return end
        changeCurrentBuyCount(64)
    end
    
    self.dialog.actionButtons.close.onTouch = function()
        if self.isClosing then return end
        self:close()
        -- После закрытия полностью перерисовать интерфейс
        if self.app and self.app.currentScreen and self.app.currentScreen.ui then
            self.app.currentScreen.ui:drawInterface()
        end
    end
    
    self.dialog.actionButtons.maximize.onTouch = function()
        if self.isClosing then return end
        self:close()
        -- После закрытия полностью перерисовать интерфейс
        if self.app and self.app.currentScreen and self.app.currentScreen.ui then
            self.app.currentScreen.ui:drawInterface()
        end
    end
    
    self.dialog.actionButtons.minimize.onTouch = function()
        if self.isClosing then return end
        self:close()
        -- После закрытия полностью перерисовать интерфейс
        if self.app and self.app.currentScreen and self.app.currentScreen.ui then
            self.app.currentScreen.ui:drawInterface()
        end
    end
    
    if self.item.prices and #self.item.prices > 0 then
        for i = 1, #self.item.prices do
            local priceItem = self.item.prices[i]
            local priceText = tostring(priceItem.displayName or "Неизвестно") .. " x" .. tostring(priceItem.count or 1)
            
            if self.config.language and self.config.language.price_item_mask then
                -- Безопасное форматирование
                local count = tonumber(priceItem.count) or 1
                local success, result = pcall(function()
                    return string.format(
                        self.config.language.price_item_mask,
                        priceItem.displayName or "Неизвестно",
                        count
                    )
                end)
                
                if success then
                    priceText = result
                end
            end
            
            self.dialog:addChild(GUI.button(
                math.floor(self.dialog.width / 2 - math.floor(self.dialog.width / 3) / 2),
                currentY,
                math.floor(self.dialog.width / 3),
                3,
                self.config.colors.mainColor,
                self.config.colors.white,
                self.config.colors.mainColorPressed,
                self.config.colors.white,
                priceText
            )).onTouch = function()
                selectedPrice = priceItem
                updateDisplayPrice()
            end
            
            currentY = currentY + 4
        end
    end
    
    local buttonText = "Купить"
    if itemType == "sell" then
        buttonText = "Продать"
    end
    
    self.dialog:addChild(GUI.button(
        math.floor(self.dialog.width / 2 - (unicode.len(buttonText) + 10) / 2),
        self.dialog.height - 5,
        math.floor(unicode.len(buttonText) + 10),
        3,
        self.config.colors.mainColor,
        self.config.colors.white,
        self.config.colors.mainColorPressed,
        self.config.colors.white,
        "Купить"
    )).onTouch = function()
        if self.controller then
            local result = self.controller:processBalanceTransaction(self.item, currentBuyCount)
            
            if result.success then
                -- Устанавливаем флаг, что диалог закрывается
                self.isClosing = true
                -- Сначала закрываем диалог полностью
                self:close()
                
                -- Полностью перерисовываем интерфейс
                if self.app and self.app.currentScreen and self.app.currentScreen.ui then
                    self.app.currentScreen.ui:drawInterface()
                end
                -- Затем показываем сообщение об успешной покупке
                self:showMessage(result.message, result.color)
                if self.onTransactionComplete then
                    self.onTransactionComplete()
                end
            else
                self:showError(result.message)
            end
        else
            self:showError("Controller is not initialized")
        end
    end
    
    self.application:draw()
    
    return self
end

function ShopItemDialog:close()
    if self.dialog then
        -- Устанавливаем флаг, что диалог закрывается
        self.isClosing = true
        
        -- Отключаем обработчики событий всех кнопок, чтобы предотвратить взаимодействие с закрытым диалогом
        if self.dialog.children then
            for _, child in pairs(self.dialog.children) do
                if child.onTouch then
                    child.onTouch = nil
                end
            end
        end
        
        -- Сначала проверяем, существует ли компонент и не был ли он уже удален
        if self.dialog.children then  -- Если у объекта нет children, значит он уже удален или поврежден
            -- Удаляем диалог из дерева компонентов
            self.dialog:remove()
            
            -- Дополнительная очистка всех дочерних элементов
            if self.dialog.children then
                self.dialog.children = {}
            end
        end
        
        -- Очищаем ссылку на диалог
        self.dialog = nil
        
        -- Запускаем callback для уведомления о закрытии
        if self.onClose then
            self.onClose()
        else
            -- Только если нет callback, делаем перерисовку
            self.application:draw(true)
        end
    end
end

-- Внутренний метод для отображения всплывающих сообщений с таймером
function ShopItemDialog:showMessageWithTimer(message, color, timeoutSeconds)
    -- Проверка, что приложение инициализировано
    if not self.application then
        return nil
    end
    
    local event = require("event")
    local messageLength = unicode.len(message)
    local messageWindow = self.application:addChild(GUI.window(
        math.floor(self.app.screenWidth / 2 - messageLength / 2 - 4),
        math.floor(self.app.screenHeight / 2 - 2),
        messageLength + 8,
        5
    ))
    
    -- Add background panel for better visibility
    messageWindow:addChild(GUI.panel(1, 1, messageWindow.width, messageWindow.height, 0xFFFFFF))
    
    -- Добавляем текст сообщения
    messageWindow:addChild(GUI.text(
        4,
        3,
        color,
        message
    ))
    
    -- Добавляем кнопку ОК с таймером автозакрытия
    local timeRemaining = timeoutSeconds or 5
    
    local okButton = messageWindow:addChild(GUI.button(
        math.floor(messageWindow.width / 2 - 5),
        4,
        10,
        1,
        self.config.colors.mainColor,
        self.config.colors.white,
        self.config.colors.mainColorPressed,
        self.config.colors.white,
        "OK (" .. timeRemaining .. ")"
    ))

    okButton.onTouch = function()
        if okButton.timer then
            event.cancel(okButton.timer)
        end
        if messageWindow and messageWindow.parent then
            messageWindow:remove()
            self.application:draw()
        end
    end
    
    -- Функция обновления таймера
    local function updateTimer()
        timeRemaining = timeRemaining - 1
        okButton.text = "OK (" .. timeRemaining .. ")"
        
        if not messageWindow or not messageWindow.parent or not self.application then
            if okButton.timer then
                event.cancel(okButton.timer)
            end
            return false
        end
        
        self.application:draw()
        
        if timeRemaining <= 0 then
            if messageWindow and messageWindow.parent then
                messageWindow:remove()
                self.application:draw()
            end
            return false -- остановить таймер
        end
        
        return true -- продолжить таймер
    end
    
    -- Запускаем таймер, который срабатывает каждую секунду
    okButton.timer = event.timer(1, updateTimer, timeRemaining)
    
    -- Сохраняем таймер в окне и добавляем обработчик удаления
    messageWindow.timer = okButton.timer
    messageWindow.onRemove = function()
        if messageWindow and messageWindow.timer then
            event.cancel(messageWindow.timer)
            messageWindow.timer = nil
        end
    end
    
    self.application:draw()
    return messageWindow
end

-- Показать обычное сообщение
function ShopItemDialog:showMessage(message, color)
    return self:showMessageWithTimer(message, color or self.config.colors.mainColor, 5)
end

-- Показать сообщение об ошибке
function ShopItemDialog:showError(message)
    return self:showMessageWithTimer(message, self.config.colors.red, 3)
end

return ShopItemDialog
