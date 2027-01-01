// Labels are localized here. Key combinations come from the running KDL tree.
const names = {
    start: ["Пуск", "Start"],
    search: ["Поиск приложений", "App search"],
    settings: ["Настройки", "Settings"],
    clipboard: ["Буфер обмена", "Clipboard history"],
    files: ["Файлы", "File manager"],
    browser: ["Браузер по умолчанию", "Default browser"],
    keys: ["Сочетания клавиш", "Keyboard shortcuts"],
    nimb: ["Нимб", "Nimb"],
    terminal: ["Терминал", "Terminal"],
    language: ["Смена раскладки", "Switch keyboard layout"],
    close: ["Закрыть окно", "Close window"],
    overview: ["Обзор", "Overview"],
    nextwindow: ["Следующее окно", "Next window"],
    prevwindow: ["Предыдущее окно", "Previous window"],
    nextapp: ["Следующее окно приложения", "Next window of this app"],
    prevapp: ["Предыдущее окно приложения", "Previous window of this app"],
    floating: ["Плавающее окно", "Toggle floating"],
    floatfocus: ["Фокус между слоями", "Switch floating/tiling focus"],
    maximize: ["Развернуть колонку", "Maximize column"],
    fullscreen: ["На весь экран", "Fullscreen"],
    preset: ["Пресеты ширины", "Cycle column widths"],
    half: ["Половина ширины", "Half width"],
    narrower: ["Сузить колонку", "Narrow column"],
    wider: ["Расширить колонку", "Widen column"],
    center: ["Центрировать", "Center column"],
    joinleft: ["Объединить / отделить слева", "Join / split left"],
    joinright: ["Объединить / отделить справа", "Join / split right"],
    left: ["Фокус влево", "Focus left"],
    right: ["Фокус вправо", "Focus right"],
    up: ["Фокус вверх", "Focus up"],
    down: ["Фокус вниз", "Focus down"],
    moveleft: ["Колонку влево", "Move column left"],
    moveright: ["Колонку вправо", "Move column right"],
    moveup: ["Окно вверх", "Move window up"],
    movedown: ["Окно вниз", "Move window down"],
    prevworkspace: ["Рабочий стол выше", "Workspace above"],
    nextworkspace: ["Рабочий стол ниже", "Workspace below"],
    moveprev: ["Переместить на стол выше", "Move to workspace above"],
    movenext: ["Переместить на стол ниже", "Move to workspace below"],
    previous: ["Предыдущий стол", "Previous workspace"],
    workspace: ["Перейти на стол", "Go to workspace"],
    send: ["Колонку на стол", "Move column to workspace"],
    volup: ["Громче", "Volume up"],
    voldown: ["Тише", "Volume down"],
    mute: ["Выключить звук", "Mute"],
    play: ["Пуск / пауза", "Play / pause"],
    prev: ["Предыдущий трек", "Previous track"],
    next: ["Следующий трек", "Next track"],
    brighter: ["Ярче", "Brightness up"],
    dimmer: ["Темнее", "Brightness down"],
    shot: ["KUON Capture · область", "KUON Capture · region"],
    screen: ["Быстрый снимок экрана", "Quick full screen"],
    help: ["Подсказки Niri", "Niri shortcuts"],
    exit: ["Завершить сеанс", "Log out"]
};

function label(key, ru) {
    return names[key] ? names[key][ru ? 0 : 1] : key;
}

function display(combos, mod) {
    let values = combos;
    if (combos.length === 9 && combos.every((c, i) => c.endsWith("+" + (i + 1))))
        values = [combos[0] + "…9"];
    const keys = {Mod: mod, Super: "Win", Return: "Enter", Minus: "−", Equal: "=", Backslash: "\\",
        Slash: "/", bracketleft:"[", bracketright:"]", Comma:",", Period:".", grave:"\u0060", Page_Up:"PgUp", Page_Down:"PgDn",
        Left:"←", Up:"↑", Right:"→", Down:"↓"};
    return values.map(s => s.split("+").map(k => keys[k] || k).join("+")).join("  /  ");
}
