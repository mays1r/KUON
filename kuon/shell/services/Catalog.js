// Pure functions used by both the list and the compact search.
function normalize(text) {
    return (text || "").toLowerCase().replace(/ё/g, "е").trim();
}

function build(entries, ru) {
    return entries.map(app => {
        let name = (ru ? app.ru : app.en) || app.en || app.ru;
        return Object.assign({}, app, {
            name: name,
            key: normalize(name),
            alternate: normalize(ru ? app.en : app.ru),
            executable: normalize(app.exe)
        });
    }).sort((a, b) => a.name.localeCompare(b.name));
}

function search(apps, query) {
    const term = normalize(query);
    if (!term)
        return apps;
    const hits = [];
    for (const a of apps) {
        let score = 10;
        for (const key of [a.key, a.alternate, a.executable]) {
            const start = key.indexOf(term);
            if (start >= 0)
                score = Math.min(score, key === term ? 0 : start === 0 ? 1 : 2);
        }
        if (score < 10)
            hits.push({app: a, score: score});
    }
    return hits.sort((a, b) => a.score - b.score).map(hit => hit.app);
}

function suggested(apps) {
    const chosen = [];
    for (const group of ["TerminalEmulator", "WebBrowser", "FileManager", "TextEditor",
                         "Graphics", "AudioVideo", "Development", "Office"]) {
        const candidate = (group === "TerminalEmulator" && apps.find(a => a.id === "foot.desktop"))
            || apps.find(a => a.categories.includes(group) && !chosen.includes(a.id));
        if (candidate)
            chosen.push(candidate.id);
        if (chosen.length === 4)
            break;
    }
    return chosen;
}
