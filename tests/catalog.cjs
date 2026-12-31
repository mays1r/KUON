// Execute the same pure functions that the QML delegates import.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const catalog = Object.create(null);
vm.runInNewContext(fs.readFileSync("kuon/shell/services/Catalog.js", "utf8"), catalog);
const entries = [
    {id:"editor.desktop", en:"Text Editor", ru:"Текстовый редактор", exe:"edit", categories:["TextEditor"]},
    {id:"foot.desktop", en:"Foot", ru:"Foot", exe:"foot", categories:["TerminalEmulator"]},
    {id:"note.desktop", en:"Footnote", ru:"Подсчёт", exe:"fn", categories:["Utility"]}
];
const apps = catalog.build(entries, true);
const ids = query => Array.from(catalog.search(apps, query), app => app.id);
assert.deepEqual(ids(" FOOT "), ["foot.desktop", "note.desktop"]);
assert.deepEqual(ids("ТЕКСТ"), ["editor.desktop"]);
assert.deepEqual(ids("подсчет"), ["note.desktop"]);
assert.deepEqual(ids("ediTOr"), ["editor.desktop"]);
assert.deepEqual(ids("fn"), ["note.desktop"]);
assert.deepEqual(ids("<script>"), []);
assert.equal(ids("  ").length, 3);
assert.equal(catalog.search(catalog.build(entries, false), "редактор")[0].name, "Text Editor");
assert.deepEqual(Array.from(catalog.suggested(apps)), ["foot.desktop", "editor.desktop"]);
assert.deepEqual(Array.from(catalog.suggested([])), []);
console.log("Catalog: 10 assertions passed");

const pages = Object.create(null);
vm.runInNewContext(fs.readFileSync("kuon/shell/settings/Pages.js", "utf8"), pages);
for (const ru of [true, false]) {
    const groups = pages.catalog(ru);
    const items = groups.flatMap(group => group.tabs);
    assert.equal(groups.length, 9);
    assert.equal(items[0].id, "home");
    assert.equal(items.length, new Set(items.map(page => page.id)).size);
    for (const page of items)
        assert(fs.existsSync("kuon/shell/settings/" + page.file + ".qml"), page.file);
    for (const [query, route] of [["backup","backups"], ["копии","backups"], ["workspaces","panel"], ["затмение","panel"], ["eclipse","panel"], ["Win","bindings"], ["gestures","bindings"], ["жесты","bindings"], ["Главная","home"], ["панель задач","panel"], ["clock time","calendar"],
            ["taskbar","panel"], ["акцент","style"], ["затемнение","wallpaper"], ["мышь","pointer"],
            ["cursor","cursors"], ["gaps","layout"], ["motion","motion"], ["звук","audio"], ["пуск","start"]])
        assert.equal(pages.match(groups, query)[0].id, route, query);
}
console.log("Settings destinations and bilingual search passed");
