local component = require("component")
local GUI = require("GUI")
local event = require("event")
local gpu = component.gpu

local App = {}
App.__index = App

function App.new(config)
    local self = setmetatable({}, App)
    
    -- Store configuration
    self.config = config
    
    -- Initialize core components
    self.application = GUI.application()
    
    -- Set up screen dimensions
    self:setResolution()
    
    -- Current active screen
    self.currentScreen = nil
    
    -- Available screens
    self.screens = {}
    
    -- Register global event handler
    event.interruptingEnabled = false
    
    -- Auth timer event
    self.authTimerEventId = nil
    
    -- Block notification flag
    self.blockNotificationShown = false
    return self
end

function App:setResolution()
    local maxWidth, maxHeight = gpu.getViewport()
    gpu.setResolution(maxWidth, maxHeight)
    self.screenWidth = maxWidth
    self.screenHeight = maxHeight
    
    -- Update config for UI elements
    self.config.constants.listWidth = math.floor(self.screenWidth * 0.8)
    self.config.constants.listHeight = self.screenHeight - 12
end

function App:registerScreen(name, screen)
    self.screens[name] = screen
    screen:setApp(self)
end

function App:navigate(screenName, params)
    -- Cleanup current screen if exists
    local prevScreen = self.currentScreen
    if prevScreen then
        prevScreen:hide()
    end
    
    -- Восстанавливаем базовый обработчик событий приложения
    -- Это критически важно, так как другие экраны могли его заменить
    self.application.eventHandler = function(workspace, object, ...)
        return self:eventHandler(workspace, object, ...)
    end
    
    -- Get the requested screen
    local nextScreen = self.screens[screenName]
    if not nextScreen then
        error("Screen not found: " .. screenName)
    end
    
    -- Передаем состояние авторизации между экранами
    if prevScreen and prevScreen.model and nextScreen.model then
        -- Копируем важные свойства состояния авторизации
        if prevScreen.model.isLoggedIn then
            nextScreen.model.isLoggedIn = prevScreen.model.isLoggedIn
            nextScreen.model.currentUser = prevScreen.model.currentUser
            nextScreen.model.loginTimestamp = prevScreen.model.loginTimestamp
            nextScreen.model.autoLogoutTime = prevScreen.model.autoLogoutTime
            
            -- Обновляем таймер входа при переходе между экранами
            nextScreen.model:updateLoginTimer()
        end
    end
    
    -- Show the new screen
    self.currentScreen = nextScreen
    nextScreen:show(params)
    
    self:draw()
end

function App:getCurrentScreen()
    return self.currentScreen
end

function App:start(initialScreen, params)
    -- Установка обработчика событий
    self.application.eventHandler = function(workspace, object, ...)
        return self:eventHandler(workspace, object, ...)
    end
    -- Navigate to the initial screen
    self:navigate(initialScreen or "setup", params)
    
    -- Start the auth timer
    self:startAuthTimer()
    
    -- Start the application
    self.application:start()
end

function App:eventHandler(workspace, object, ...)
    local args = table.pack(...)
    local user = nil
    local eventType = args[1]

    -- Получаем имя пользователя из 5,6-го аргумента
    if args[5] and type(args[5]) == "string" then
        user = args[5]
    elseif args[6] and type(args[6]) == "string" then
        user = args[6]
    end
    
    -- Get the current model state
    local model = self:getModel()
    local isLoggedIn = model and model:isUserLoggedIn()
    local currentUser = model and model.currentUser
    
    -- Обновляем таймер при любом взаимодействии авторизованного пользователя
    -- Проверка только на наличие модели и авторизации
    if model and isLoggedIn then
        -- Если пользователь указан в событии, проверяем совпадение с текущим
        if not user or user == currentUser then
            -- Сбрасываем таймер
            model:updateLoginTimer()
            
            -- Обновляем отображение в UI
            if self.currentScreen
            and self.currentScreen.ui
            and self.currentScreen.ui.updateLoginTimer then
                self.currentScreen.ui:updateLoginTimer(model:getRemainingTime())
            end
        end
    end
    -- Проверяем, является ли пользователь администратором
    if user and self.config and self.config.admins then
        for _, admin in ipairs(self.config.admins) do
            if user == admin then
                return false -- Администраторы могут делать всё что угодно
            end
        end
    end
    
    -- Если пользователь залогинен, но события от другого пользователя
    if isLoggedIn and eventType and user and currentUser and user ~= currentUser then
        -- Проверяем кнопку логина/выхода - только они разрешены
        if eventType == "touch" and object and self.currentScreen and self.currentScreen.ui then
            if (self.currentScreen.ui.loginButton and object == self.currentScreen.ui.loginButton) or
               (self.currentScreen.ui.logoutButton and object == self.currentScreen.ui.logoutButton) then
                return false -- Разрешаем нажатие на кнопки логина/выхода
            end
        end

        -- Блокируем все остальные события
        workspace:consumeEvent()
        return true -- Завершаем обработку
    end
    
    -- Если не удалось определить пользователя, пытаемся получить его из модели
    if not user and eventType == "touch" then
        if model and model:isUserLoggedIn() then
            user = model.currentUser
        end
    end
    
    -- Only process login events and user detection when we have a valid model
    if model then
        -- Передаем информацию о пользователе в текущий экран ТОЛЬКО если пользователь уже авторизован
        if user and self.currentScreen and isLoggedIn and user == currentUser then
            self.currentScreen:onUserChanged(user)
        end
        
        -- Determine if this event should be blocked
        local shouldBlock = false
        
        -- Специальное исключение для кнопки входа
        -- Для определения используем наличие loginButton в workspace/application
        if eventType == "touch" and object then
            -- Проверяем, есть ли кнопка логина в интерфейсе
            if self.currentScreen and self.currentScreen.ui and self.currentScreen.ui.loginButton then
                -- Если кнопка существует и именно по ней кликнули
                if object == self.currentScreen.ui.loginButton then
                    return false -- Разрешаем событие
                end
            end
        end
        
        if not isLoggedIn then
            -- Не блокировать событие входа для кнопки логина
            if eventType == "touch" then
                -- Если не залогинен, но нажатие на кнопку логина - разрешить
                if self.currentScreen and self.currentScreen.ui and self.currentScreen.ui.loginButton then
                    -- Сначала проверяем напрямую объект
                    if object == self.currentScreen.ui.loginButton then
                        return false -- Разрешаем событие
                    end

                    -- Затем проверяем по имени (для надежности)
                    if object and object.name and object.name == "loginButton" then
                        return false -- Разрешаем событие
                    end
                end
            end
            
            -- Разрешаем неавторизованным пользователям просматривать интерфейс
            return false
        end

        -- If blocking is required, stop event propagation
        if shouldBlock and object then
            workspace:consumeEvent()
            return true
        end
    end
    
    return false
end

function event.shouldInterrupt()
    return false
end

function App:draw()
    if self.application then
        self.application:draw()
    end
end

function App:getModel()
    if self.currentScreen and self.currentScreen.model then
        return self.currentScreen.model
    end
    return nil
end

function App:startAuthTimer()
    -- Cancel existing timer if it exists
    if self.authTimerEventId then
        event.cancel(self.authTimerEventId)
    end
    
    -- Create a new timer that fires every second
    self.authTimerEventId = event.timer(1, function()
        local model = self:getModel()
        if model and model:isUserLoggedIn() then
            local remainingTime = model:getRemainingTime()
            
            -- Update UI if timer has changed
            if self.currentScreen and self.currentScreen.ui and 
               self.currentScreen.ui.updateLoginTimer then
                self.currentScreen.ui:updateLoginTimer(remainingTime)
            end
            
            -- Auto logout if time is up
            if remainingTime <= 0 then
                -- Запоминаем текущего пользователя для логирования
                local prevUser = model.currentUser
                
                -- Выполняем выход
                model:logout()
                
                -- Полное обновление интерфейса
                if self.currentScreen then
                    self.currentScreen:onLogout()
                    -- Полная перерисовка интерфейса после выхода
                    if self.currentScreen.ui and self.currentScreen.ui.drawInterface then
                        self.currentScreen.ui:drawInterface()
                    end
                end
                
                self:draw()
            end
        end
        return true  -- Keep the timer running
    end, math.huge)  -- Repeat indefinitely
end

function App:stopAuthTimer()
    if self.authTimerEventId then
        event.cancel(self.authTimerEventId)
        self.authTimerEventId = nil
    end
end

return App
