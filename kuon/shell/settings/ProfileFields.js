// Labels for the portable schema. Only already validated scalar values arrive.
const labels = {
    language:["Язык", "Language"], animations:["Анимации оболочки", "Shell motion"],
    height:["Высота панели", "Panel height"], size:["Масштаб меню", "Menu scale"],
    accent:["Акцент", "Accent"], start:["Пуск", "Start"], fit:["Масштаб обоев", "Wallpaper fit"],
    compactPanel:["Компактная панель", "Legacy compact panel"], labels:["Подписи окон", "Window labels"],
    browserKey:["Браузер", "Browser"], terminalKey:["Терминал", "Terminal"], nimbKey:["Нимб", "Nimb"],
    gaps:["Отступы", "Gaps"], ring:["Рамка фокуса", "Focus ring"], radius:["Скругление", "Corner radius"],
    width:["Ширина окна", "Window width"], center:["Центрирование", "Centering"],
    workspaceBack:["Возврат на стол", "Switch back"], windowMotion:["Анимации окон", "Window motion"],
    windowSpeed:["Скорость окон", "Window speed"], uiSpeed:["Скорость меню", "Menu speed"],
    listStart:["Каталог в Пуске", "Start catalogue"], occupiedOnly:["Занятые столы", "Occupied workspaces"],
    showDate:["Дата", "Date"], twelveHour:["12-часовой формат", "12-hour clock"],
    panelAccent:["Акцент панели", "Panel accent"], wallpaperDim:["Затемнение", "Dimming"],
    order:["Порядок плагинов", "Plugin order"], enabled:["включён", "enabled"], position:["место", "position"],
    interval:["интервал", "interval"], units:["единицы", "units"], memory:["память", "memory"],
    palette:["палитра", "palette"], canvas:["фон", "background"], ink:["текст", "text"],
    opacity:["непрозрачность", "opacity"], barOpacity:["фон панели", "panel opacity"],
    nimbOpacity:["фон Нимба", "Nimb opacity"], nimbHeight:["высота Нимба", "Nimb height"],
    nimbWidth:["ширина Нимба", "Nimb width"], nimbTime:["переход Нимба", "Nimb transition"],
    stroke:["границы", "borders"], rounding:["скругление", "corners"], presets:["Пресеты", "Presets"],
    scale:["шкала", "scale"], caption:["подпись", "caption"], wallpaper:["Обои", "Wallpaper"]
};
const words = {
    compact:"Компактный", expanded:"Полный", cover:"Заполнить", contain:"Вместить", stretch:"Растянуть",
    rose:"Пыльная роза", wine:"Вино", iris:"Ирис", left:"Слева", right:"Справа", nimb:"Нимб",
    percent:"Проценты", used:"Занято", bytes:"Байты", bits:"Биты", never:"Никогда", always:"Всегда",
    "on-overflow":"При переполнении", grid:"Сетка", mist:"Туман", city:"Ночной город", ridge:"Хребет", higan:"Хиган"
};

function label(key, ru) {
    const parts = key.split(".");
    const field = parts.pop();
    return (parts.length ? (parts[0] === "theme" && ru ? "Тема" : parts[0]) + " · " : "") + (labels[field]?.[ru ? 0 : 1] || field);
}

function display(key, value, ru) {
    if (value === null || value === undefined) return "—";
    if (typeof value === "boolean") return ru ? (value ? "Да" : "Нет") : (value ? "Yes" : "No");
    if (key.endsWith("Key")) return "Win+" + value;
    if (key === "wallpaper" && value.length > 16) return value.slice(0, 8) + "…" + value.slice(-4);
    if (["height", "gaps", "ring", "radius"].includes(key)) return value + " px";
    if (["size", "width", "uiSpeed", "windowSpeed", "wallpaperDim"].includes(key)) return value + "%";
    if (key.endsWith(".interval")) return value + (ru ? " с" : " s");
    return String(ru ? (words[value] || value) : value);
}
