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
    assert.equal(groups.length, 10);
    assert.equal(items[0].id, "home");
    assert.equal(items.length, new Set(items.map(page => page.id)).size);
    for (const page of items)
        assert(fs.existsSync("kuon/shell/settings/" + page.file + ".qml"), page.file);
    for (const [query, route] of [["плагины","plugins"], ["network monitor","plugins"], ["сетевой монитор","plugins"], ["plugins","plugins"], ["backup","backups"], ["копии","backups"], ["workspaces","panel"], ["сакура","panel"], ["height","panel"],
            ["котик.exe","plugins"], ["kitty.exe","plugins"], ["nimb","plugins"], ["Win","bindings"], ["gestures","bindings"], ["жесты","bindings"], ["Главная","home"], ["панель задач","panel"], ["clock time","calendar"],
            ["taskbar","panel"], ["акцент","style"], ["затемнение","wallpaper"], ["мышь","pointer"],
            ["cursor","cursors"], ["gaps","layout"], ["motion","motion"], ["звук","audio"], ["пуск","start"]])
        assert.equal(pages.match(groups, query)[0].id, route, query);
}
console.log("Settings destinations and bilingual search passed");

const cat = Object.create(null);
vm.runInNewContext(fs.readFileSync("kuon/shell/plugins/CatMotion.js", "utf8"), cat);
for (const invalid of [null, undefined, NaN, -1, 101, "10"])
    assert.equal(cat.stage(invalid, 3), -1);
for (const [value, gait] of [[0,0], [11,0], [12,1], [34,1], [35,2], [69,2], [70,3], [100,3]])
    assert.equal(cat.stage(value, -1), gait);
for (const [gait, threshold] of [[1,12], [2,35], [3,70]]) {
    assert.equal(cat.stage(threshold - 1, gait), gait);
    assert.equal(cat.stage(threshold - 2, gait), gait - 1);
}
assert.equal(cat.stage(0, 3), 0);
console.log("Cat activity thresholds and hysteresis passed");

const samples = Object.create(null);
vm.runInNewContext(fs.readFileSync("kuon/shell/plugins/Samples.js", "utf8"), samples);
const idle = samples.cpu("cpu 10 0 5 30 0 0 0 0 5 0");
assert.equal(idle.percent, null);
assert.equal(samples.cpu("cpu 12 0 8 44 1 0 0 0 6 0\ncpu0 ...", idle).percent, 25);
assert.equal(samples.cpu("cpu 1 0 1 4 0 0 0 0", idle).percent, null);
assert.equal(samples.cpu("cpu 1 2 3"), null);
assert.equal(samples.memory("MemTotal: 400 kB\nMemFree: 50 kB\nMemAvailable: 100 kB").percent, 75);
assert.equal(samples.memory("MemTotal: 1 kB"), null);
assert.equal(samples.route("wifi 00000000 0 0003 0 0 300 00000000\neth0 00000000 0 0003 0 0 100 00000000"), "eth0");
const dev = (name, rx, tx) => "  " + name + ": " + rx + " 0 0 0 0 0 0 0 " + tx + " 0 0 0 0 0 0 0\n";
const lines = dev("lo", 5000, 10000) + dev("eth0", 700, 160) + dev("wifi", 60, 80);
const first = samples.network(dev("eth0", 100, 100), "", null, 500, 2000);
assert.equal(first.down, null);
assert.equal(samples.network(lines, "", first, 2000, 2000), null);
const rates = samples.network(lines, "eth0", first, 2000, 2000);
assert.equal(rates.down, 400);
assert.equal(rates.up, 40);
assert.equal(samples.network(lines, "wifi", first, 2000, 2000).down, null);
assert.equal(samples.network(lines, "eth0", first, 18000, 2000).up, null);
assert.equal(samples.network(dev("eth0", 5, 5), "", first, 2000, 2000).down, null);
assert.equal(samples.network(dev("lo", 5, 5), "", first, 2000, 2000), null);
assert.equal(samples.amount(1250000, ["", "k", "M"]), "1.3M");
console.log("Monitor deltas, route selection, reset and unavailable states passed");

const capture = Object.create(null);
vm.runInNewContext(fs.readFileSync("kuon/shell/capture/Geometry.js", "utf8"), capture);
for (const [width, height, w, h] of [[1366, 768, 1366, 768], [1093, 614, 1366, 767], [911, 512, 1366, 768],
                                      [720, 1280, 1080, 1920]]) {
    const select = (a, b) => Array.from(capture.crop(a, b, width, height, {width:w, height:h}));
    const origin = {x:0, y:0};
    const midpoint = {x:width/2, y:height/2};
    assert.deepEqual(select({x:width+1, y:height+20}, {x:-16, y:-32}), [0, 0, w, h]);
    const left = select(origin, midpoint);
    assert.deepEqual(select(midpoint, origin), left);
    const right = select(midpoint, {x:width, y:height});
    assert.deepEqual([right[0], right[1]], [left[2], left[3]]);
    assert.deepEqual([left[2] + right[2], left[3] + right[3]], [w, h]);
}
console.log("Capture endpoints, reversal, fractional DPI and portrait outputs passed");
