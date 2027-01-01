// Work in local logical coordinates until both endpoints are known. Round
// the edges independently against the actual per-output PNG, including when
// Niri rounds the logical extent or the user selects in reverse.
function crop(a, b, width, height, frame) {
    function edge(value, extent, pixels) {
        return Math.round(Math.max(0, Math.min(1, value / extent)) * pixels);
    }
    const x1 = edge(a.x, width, frame.width);
    const x2 = edge(b.x, width, frame.width);
    const y1 = edge(a.y, height, frame.height);
    const y2 = edge(b.y, height, frame.height);
    return [Math.min(x1, x2), Math.min(y1, y2), Math.abs(x2 - x1), Math.abs(y2 - y1)];
}
