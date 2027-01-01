// Paths are in preview coordinates. The separate transparent layer is
// rasterized once at export, independently of the frozen source pixels.
function point(x, y) { return x + " " + y; }

function begin(kind, x, y) {
    return {kind, x, y, points:[[x, y]], path: "M" + point(x, y)};
}

function quadratic(u, v, x, y) {
    return "Q" + point(u, v) + " " + point((u + x) / 2, (v + y) / 2);
}

function draw(draft, x, y, weight, finish) {
    const a = draft.x, b = draft.y, dx = x - a, dy = y - b;
    if (draft.kind === "pen") {
        const [u, v] = draft.points[draft.points.length - 1];
        // Subpixel jitter adds needless tessellation. Retain a smoothed
        // midpoint curve and a separate tail, including for closed loops.
        if (Math.hypot(x - u, y - v) < 2 && !finish) return "";
        if (draft.points.length >= 2048) {
            // Bound tessellation without freezing long strokes. Keep the two
            // endpoints and reduce the older samples to every other point.
            draft.points = draft.points.filter((p, i) => i >= 1536 || i % 2 === 0);
            draft.path = "M" + point(a, b);
            for (let i = 1; i < draft.points.length; i++)
                draft.path += quadratic(...draft.points[i-1], ...draft.points[i]);
        }
        draft.path += quadratic(u, v, x, y);
        draft.points.push([x, y]);
        return draft.path + "L" + point(x + .01, y);
    }
    const length = Math.hypot(dx, dy);
    if (length < 3) return "";
    if (draft.kind === "frame")
        return draft.path + "H" + x + "V" + y + "H" + a + "Z";
    if (draft.kind === "oval") {
        if (Math.min(Math.abs(dx), Math.abs(dy)) < 2) return "";
        const cy = (b + y) / 2;
        const arc = "A" + point(Math.abs(dx / 2), Math.abs(dy / 2)) + " 0 1 0 ";
        return "M" + point(a, cy) + arc + point(x, cy) + arc + point(a, cy) + "Z";
    }
    const t = Math.min(.42, (10 + weight * 1.5) / length);
    const head = f => point(x - t * (dx + f * dy), y - t * (dy - f * dx));
    return draft.path + "L" + point(x, y) + "M" + head(.57) + "L" + point(x, y) + " " + head(-.57);
}
