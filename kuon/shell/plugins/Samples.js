// Linux user and nice counters already include guest time.
function cpu(text, before) {
    const line = text.split("\n", 1)[0].trim().split(/\s+/);
    if (line.shift() !== "cpu" || line.length < 8) return null;
    const fields = line.slice(0, 8).map(Number);
    if (!fields.every(n => Number.isFinite(n) && n >= 0)) return null;
    const total = fields.reduce((sum, n) => sum + n, 0);
    const idle = fields[3] + fields[4];
    const ticks = total - (before?.total ?? total);
    const rest = idle - (before?.idle ?? idle);
    const percent = ticks > 0 && rest >= 0 && rest <= ticks ? Math.round(100 * (1 - rest / ticks)) : null;
    return {total, idle, percent};
}

function memory(text) {
    const read = key => {
        const match = text.match(new RegExp("^" + key + ":\\s+(\\d+)\\s+kB", "m"));
        return match ? Number(match[1]) : null;
    };
    const total = read("MemTotal"), available = read("MemAvailable");
    if (!total || available === null || available > total) return null;
    const used = total - available;
    return {total, available, used, percent: Math.round(100 * used / total)};
}

function route(text) {
    let metric = Infinity, device = "";
    for (const line of text.trim().split("\n")) {
        const fields = line.trim().split(/\s+/);
        if (fields[1] === "00000000" && fields[7] === "00000000" &&
            (parseInt(fields[3], 16) & 1) && Number(fields[6]) < metric) {
            device = fields[0];
            metric = Number(fields[6]);
        }
    }
    return device;
}

// Select a single interface. Never add VPN/bridge traffic to its carrier.
function network(text, preferred, before, time, period) {
    const entries = [];
    for (const line of text.split("\n")) {
        const split = line.lastIndexOf(":");
        if (split < 0) continue;
        const name = line.slice(0, split).trim();
        const fields = line.slice(split + 1).trim().split(/\s+/);
        const rx = Number(fields[0]), tx = Number(fields[8]);
        if (name && name !== "lo" && fields.length >= 16 && Number.isSafeInteger(rx)
                && Number.isSafeInteger(tx) && rx >= 0 && tx >= 0) entries.push({name, rx, tx});
    }
    const current = entries.find(v => v.name === preferred) || (!preferred && entries.length === 1 ? entries[0] : null);
    if (!current) return null;
    const elapsed = time - (before?.time ?? time);
    const valid = current.name === before?.name && elapsed > 0 && elapsed <= period * 4
        && current.rx >= before.rx && current.tx >= before.tx;
    return {name:current.name, rx:current.rx, tx:current.tx, time,
            down:valid ? (current.rx - before.rx) * 1000 / elapsed : null,
            up:valid ? (current.tx - before.tx) * 1000 / elapsed : null};
}

function amount(value, suffixes) {
    if (value === null || value === undefined || !Number.isFinite(value)) return "—";
    let unit = 0;
    while (value >= 999.5 && unit < suffixes.length - 1) { value /= 1000; unit++; }
    return value.toFixed(unit && value < 9.95 ? 1 : 0) + suffixes[unit];
}

function degrees(raw) {
    const value = raw.trim();
    if (!/^-?[0-9]{1,6}$/.test(value)) return null;
    const celsius = Number(value) / 1000;
    return celsius >= -40 && celsius <= 150 ? celsius : null;
}
