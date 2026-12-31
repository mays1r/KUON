// Schmitt thresholds in percentage points. A single noisy sample near
// a boundary should not repeatedly alternate between two gaits.
function stage(cpu, previous) {
    if (cpu == null || !Number.isFinite(cpu) || cpu < 0 || cpu > 100) return -1;
    for (const [level, threshold] of [[3, 70], [2, 35], [1, 12]]) {
        if (cpu >= threshold || (previous >= level && cpu > threshold - 2))
            return level;
    }
    return 0;
}
