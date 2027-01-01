// Titles and search terms share the same destination, regardless of UI language.
function catalog(ru) {
    const list = [];
    function group(icon, title, english) {
        list.push({ icon, title: ru ? title : english, words: title+" "+english, tabs:[] });
    }
    function tab(id, file, title, english, keywords, hint, tip) {
        const parent = list[list.length-1];
        parent.tabs.push({id, file, title: ru ? title : english, category:list.length-1,
                          words: [title, english, keywords].join(" "), hint: ru ? hint : tip});
    }
    group("home","Главная","Home");
    tab("home","Home","Главная","Home","быстрый доступ quick access","","");
    group("window", "Система", "System");
    tab("display","Display","Экран","Display","монитор выход разрешение яркость подсветка масштаб частота герц ориентация ночной свет гамма цвет monitor screen resolution scale refresh rate rotation gamma night light brightness",
        "При смене режима проверьте чёткость текста и границы изображения. Если экран погас, подождите 15 секунд. KUON вернёт прежний режим.",
        "Check the screen edges and text after changing modes. If the picture disappears, wait 15 seconds for KUON to restore the previous mode.");
    tab("audio","Audio","Звук","Sound","громкость динамики микрофон аудио наушники вывод ввод mute volume output input audio headphones microphone pipewire wireplumber",
        "Выбор устройства меняет стандартный вход или выход WirePlumber. Некоторые приложения запоминают собственный маршрут звука.",
        "Device selection changes WirePlumber defaults. Some apps remember their own audio routing.");
    tab("power","Energy","Питание","Power","заряд батарея аккумулятор сеть энергосбережение производительность профиль battery charging energy saver performance balanced",
        "Список профилей сообщает системная служба питания. Доступность зависит от платформы и её состояния.",
        "Power profiles come from the system power service. Availability depends on the platform and its current state.");
    tab("calendar","Calendar","Календарь","Calendar","дата время месяц часы time date month clock",
        "Стрелки меняют месяц. Кнопка «Сегодня» возвращает к текущей дате. Время берётся из системы.",
        "Use the arrows to change months. Today returns to the current date. The clock follows system time.");
    tab("clipboard","ClipboardPage","Буфер обмена","Clipboard","история обмен вставить копировать history paste copy",
        "Скопированный текст остаётся в памяти сеанса. Вставьте выбранную запись в приложение с помощью Ctrl+V.",
        "Copied text stays in session memory. Paste the selected entry in your app with Ctrl+V.");
    group("mouse","Устройства","Devices");
    tab("pointer","Pointer","Мышь и тачпад","Mouse & touchpad","ускорение прокрутка указатель скорость касание клик mouse touchpad pointer tap scroll acceleration speed libinput",
        "Скорость и ускорение применяются вместе. В режиме flat перемещение указателя пропорционально движению мыши.",
        "Apply speed and acceleration together. Flat acceleration keeps movement proportional to mouse travel.");
    tab("cursors","Cursors","Курсор","Cursor","указатель размер пакеты курсоры size xcursor pearl frost жемчуг иней",
        "Три варианта KUON и установленные пакеты. Образцы взяты из настоящих файлов Xcursor. «Восстановить» вернёт курсор Niri по умолчанию.",
        "Choose a KUON colour or an installed theme. Samples come from real Xcursor files. Restore defaults returns to the Niri cursor.");
    tab("keyboard","Keyboard","Клавиатура","Keyboard","раскладки ввод повтор клавиш задержка частота язык xkb layout repeat rate delay language",
        "Новая раскладка действует во всём сеансе KUON. Первой в списке идёт основная раскладка.",
        "The new layout applies to the KUON session. The first layout in the list is the primary one.");
    group("wifi","Сеть и Bluetooth","Network & Bluetooth");
    tab("network","Network","Сеть","Network","вай фай вайфай интернет беспроводная ethernet сеть wifi wi-fi соединение подключение сигнал кабель проводная ip networkmanager",
        "Для сохранённых сетей используется профиль NetworkManager. Новое подключение временное. KUON не сохраняет пароль после отключения.",
        "Saved networks use their NetworkManager profiles. New connections are temporary. KUON keeps no password after disconnect.");
    tab("bluetooth","BluetoothPage","Bluetooth","Bluetooth","bt блютуз блютус наушники сопряжение поиск адаптер устройства pair discovery devices bluez",
        "Переведите устройство в режим сопряжения. Если потребуется код, подтвердите его через системный агент BlueZ. Поиск длится до 25 секунд.",
        "Put the device in pairing mode. Use the system BlueZ agent for any PIN prompt. Discovery lasts up to 25 seconds.");
    group("image","Персонализация","Personalization");
    tab("wallpaper","Appearance","Обои","Wallpaper","фон фото картинка импорт изображение папка масштабирование затемнение монитор background photo folder import dim brightness scale fit png jpg",
        "Щелчок выбирает обои. Значок в углу или пробел открывает их на весь экран. «Общие» действует на экранах без своих обоев. Изображения до 32 МиБ.",
        "Click to apply. The corner icon or Space opens a full preview. Shared settings apply to displays without overrides. Up to 32 MiB per image.");
    tab("style","StylePage","Внешний вид","Appearance","пресеты темы палитра цвет акцент размер интерфейс по умолчанию прозрачность theme presets palette accent color opacity size scale",
        "Выберите тему и настройте её. Оболочка меняется сразу. «Применить» сохранит результат и обновит рамку Niri. Выход отменяет предпросмотр.",
        "Select a theme and adjust it. The shell previews changes live. Apply saves the result and updates the Niri ring. Leaving cancels the preview.");
    tab("panel","PanelPage","Панель","Taskbar","панель задач часы формат времени дата подписи окна акцентная линия значки сакура лепесток цветок высота размер рабочие столы пустые panel clock time date labels icons blossom sakura height size desktops workspaces empty",
        "Цветок отмечает рабочий стол. Наведите указатель, чтобы увидеть номер. Если «Все столы» выключены, видны только текущий стол и столы с окнами.",
        "Hover over a blossom to see its workspace number. With Show all workspaces off, only the active workspace and those with windows appear.");
    tab("start","StartMode","Пуск","Start","меню компактный расширенный compact expanded launcher menu",
        "Начните печатать в Пуске, чтобы открыть поиск. Избранное доступно в списке приложений и в расширенном меню.",
        "Type in Quick Start to search. Your pins are available in the app list and the expanded menu.");
    tab("language","Language","Язык","Language","русский английский перевод english russian language locale",
        "Язык интерфейса и раскладки клавиатуры настраиваются независимо.",
        "The interface language and keyboard layouts can be changed independently.");
    group("grid","Окна и столы","Windows & workspaces");
    tab("layout","LayoutPage","Расположение","Layout","окна отступы зазоры фокус рамка ширина колонок 50/50 скругление переключение рабочих столов niri gaps radius border ring width workspace switch columns center",
        "Ширина по умолчанию действует на новые колонки. Для активной колонки используйте сочетание с обратной косой чертой.",
        "Default width applies to new columns. Use the backslash shortcut to halve the active column.");
    tab("motion","Motion","Анимации","Motion","эффекты скорость движение плавность нимб анимации animation speed duration reduced motion",
        "Анимации оболочки и окон настраиваются отдельно. Обычная скорость сохраняет исходный ритм Нимба.",
        "Shell and window motion are independent. Normal speed preserves the original Nimb timing.");
    tab("bindings","BindingsPage","Сочетания","Shortcuts","бинды клавиши клавиатура горячие комбинации конфликт назначение shortcut bindings hotkeys conflict win super удержание подсказка жесты evdev hold tap gestures",
        "Назначить можно свободную букву A–Z. Поиск, рабочие столы и системные сочетания остаются зарезервированными.",
        "Choose a free letter A–Z. Search, workspaces and system shortcuts stay reserved.");
    group("terminal","Приложения","Applications");
    tab("apps","Applications","Все приложения","All apps","программы избранное закрепить пуск каталог desktop programs pinned favorites search",
        "Нажмите на название, чтобы запустить приложение. Звезда закрепляет его в Пуске. Доступно до восьми мест.",
        "Select a title to launch an app. Use the star to pin it in Start. There are eight slots.");
    tab("defaults","Defaults","По умолчанию","Defaults","браузер терминал файлы файловый менеджер browser file manager terminal",
        "Меняются только команды KUON. Системные ассоциации файлов и ссылки в других приложениях сохраняются.",
        "Only KUON commands change. File associations and links in other applications are left alone.");
    tab("startup","Applications","Автозапуск","Startup","при входе сеанс автоматически автозагрузка startup autostart session login",
        "Выбранные программы запускаются при следующем входе в KUON. Предпросмотр и другие сеансы не затрагиваются.",
        "Selected programs start at the next KUON login. Preview and other sessions are unaffected.");
    group("access","Доступность","Accessibility");
    tab("access","Accessibility","Интерфейс","Interface","размер текста шрифт элементы масштаб анимации движение фокус reduced motion font text size controls focus scale",
        "Розовая рамка указывает клавиатурный фокус. Выбранное значение выделяется фоном и отметкой.",
        "The rose outline follows keyboard focus. Selection uses a filled background and a mark.");
    group("plugins","Плагины","Plugins");
    tab("plugins","Plugins","Встроенные","Built-in","плагины расширения температура датчик thermal temperature sensor котик котик.exe нимб kitty.exe cat nimb системный сетевой монитор сеть скорость трафик память озу процессор extensions plugins system monitor network monitor cpu ram traffic upload download",
        "Нимб открывается у верхнего края экрана. На панели слева находятся рабочие столы, справа — индикаторы. Стрелки меняют порядок плагинов в выбранном месте.",
        "Open Nimb at the top of the screen. On the panel, Left follows workspaces and Right precedes status icons. Arrows set the order within each area.");
    group("update","Обновления","Updates");
    tab("updates","Updates","Обновления","Updates","github версия обновить проверить откат журнал релиз changelog upgrade rollback release",
        "KUON проверяет тег, коммит, результат сборки и состав файлов. Для перехода на установленную версию войдите заново.",
        "KUON checks the tag, commit, CI result and file inventory. Sign back in to use the installed version.");
    tab("about","About","О системе","About","версия процессор видеокарта графика память оборудование ядро ос about cpu gpu ram os system niri kernel hardware",
        "Сведения берутся из текущей системы. В виртуальной машине видны только устройства гостевой системы.",
        "Values come from the current system. A virtual machine reports only guest-visible hardware.");
    tab("backups","Backups","Профиль и резервные копии","Profile & backups","github kuon-save профиль бэкап бекап сохранение сохранить импорт экспорт восстановление восстановить архив перенос local profile backup export import restore portable archive zip",
        "Локальные копии работают без сети. Автоматическая копия перед восстановлением включает ваши обои. Храните ZIP в безопасном месте. Он не зашифрован.",
        "Local backups work offline. The automatic pre-restore copy includes your wallpapers. Keep ZIP files safe. They are unencrypted.");
    return list;
}

function match(groups, query) {
    const clean = s => s.toLowerCase().replace(/ё/g, "е").replace(/[‑–-]/g, "");
    const terms = clean(query).trim().replace(/^win\s*\+\s*v$/, "clipboard").split(/\s+/);
    const hits = [], secondary = [];
    for (const g of groups) {
        for (const tab of g.tabs) {
            const words = clean(g.words + " " + tab.words);
            if (terms.every(s => clean(tab.words).includes(s))) hits.push(tab);
            else if (terms.every(s => words.includes(s))) secondary.push(tab);
        }
    }
    return hits.concat(secondary);
}
