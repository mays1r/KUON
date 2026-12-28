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
