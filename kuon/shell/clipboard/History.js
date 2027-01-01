// All entries, including pins, belong to this shell process only.
function remember(entries, text, serial) {
    const found = entries.find(e => e.text === text);
    if (found && (found.pinned || entries[0] === found)) return entries;
    const rest = entries.filter(e => e !== found);
    const first = rest.findIndex(e => !e.pinned);
    if (first === -1 && rest.length === 50) return entries;
    rest.splice(first < 0 ? rest.length : first, 0, found || {serial, text, pinned: false});
    return rest.slice(0, 50);
}

function togglePin(entries, item) {
    const rest = entries.filter(e => e !== item);
    const first = rest.findIndex(e => !e.pinned);
    const index = !item.pinned ? 0 : (first < 0 ? rest.length : first);
    rest.splice(index, 0, {serial: item.serial, text: item.text, pinned: !item.pinned});
    return rest;
}

function matching(entries, search) {
    const query = search.trim().toLowerCase();
    return query ? entries.filter(e => e.text.toLowerCase().includes(query)) : entries;
}
