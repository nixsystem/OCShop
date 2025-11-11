-- Shop configuration file

-- Main configuration
local Config = {
    -- File paths
    configFilePath = "/home/ConfigFileInterfaces.txt",
    shopItemsPath = "/home/shopItems.txt",
    categoriesPath = "/home/categories.txt",
    logFilePath = "/home/shop_logs.txt",
    balanceFilePath = "/home/user_balances.dat",

    -- Network settings
    modemPort = 1012,

    -- Time settings
    timezone = 3, -- UTC+3 (Moscow Time)
    autoLogoutTime = 35, -- seconds for auto-logout
    -- Admin settings
    admins = {
        "Krobys",
        "LiwMorgan"
    },
    -- Currency settings for balance top-up
    currencies = {
        {
            id = "mcs_addons:tile.thorium_block",
            dmg = 0,
            displayName = "Блок тория",
            price = 2.7
        },
        {
            id = "dwcity:Thorium_ingot",
            dmg = 0,
            displayName = "Ториевый слиток",
            price = 0.3
        },
        {
            id = "dwcity:Thorium_ore",
            dmg = 0,
            displayName = "Ториевая руда",
            price = 0.6
        },
        {
            id = "mcs_addons:tile.thorium_imp_block",
            dmg = 0,
            displayName = "Блок обедненного тория",
            price = 2.7
        },
        {
            id = "mcs_addons:tile.thorium_reb_block",
            dmg = 0,
            displayName = "Блок обогащенного тория",
            price = 3.6
        },
        {
            id = "customnpcs:npcMoney",
            dmg = 0,
            displayName = "Деньги",
            price = 1
        }
    },
    -- UI constants
    constants = {
        screenOffset = 2,
        buttonHeight = 1,
        buttonWidth = 20,
        categoryButtonWidth = 15,
        categoryButtonGap = 1
    },
    
    -- UI color scheme
    colors = {
        background = 0x262626,      -- Темно-серый фон
        panel = 0x2D2D2D,           -- Панель
        headerPanel = 0x333333,     -- Заголовок
        activeButton = 0x444444,    -- Активная кнопка
        inactiveButton = 0x3C3C3C,  -- Неактивная кнопка
        border = 0x555555,          -- Граница
        text = 0xFFFFFF,            -- Белый текст
        secondaryText = 0xCCCCCC,   -- Серый текст
        accent = 0xFFFF88,          -- Акцентный цвет (желтый)
        highlight = 0x336699,       -- Подсветка (синий)
        highlightPressed = 0x245080,-- Нажатая подсветка
        buttonPressed = 0x555555,   -- Нажатая кнопка
        white = 0xFFFFFF,
        black = 0x000000,
        red = 0xFF0000,

        -- Обязательные для диалога цвета
        mainColor = 0x444444,
        mainColorPressed = 0x555555,
        mainColorLight = 0x336699
    },
    
    -- UI text and messages
    language = {
        title = "LOLY SHOP",
        sorry_not_enough_price_mask = "Извините, вы достали из сундука %d %s. Положите обратно",
        chosen_interface_mask = "Выбранный адрес: %s",
        chosen_crystal_mask = "Выбранный адрес: %s",
        price_item_mask = "Цена: %s - %d шт",
        buy_item_mask = "Купить %s - %d шт",
        sell_item_mask = "Продать %s - %d шт",
        me_present_mask = "В наличии: %d шт",
        not_enough_me = "Извините, данного количества нет в наличии",
        not_enough_price_mask = "Недостаточно %s для оплаты. Нужно %d, в сундуке %d",
        thank_buying = "Благодарим за покупку!",
        thank_selling = "Благодарим за продажу!",
        search_placeholder = "Поиск предметов",
        no_items_found = "Предметы не найдены",
        file_error = "Ошибка чтения файла предметов",
        all_categories = "Все категории",
        component_missing = "Компонент %s недоступен",
        file_write_error = "Ошибка записи файла: %s",
        file_read_error = "Ошибка чтения файла: %s"
    }
}

return Config