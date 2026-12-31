// Original KUON sprite artwork. No runtime generator or image dependencies.
// node tools/kitten.cjs | magick -size 288x104 -depth 8 rgba:- -strip PNG32:kuon/shell/assets/cat.png
const pixels = Buffer.alloc(288 * 104 * 4);
const colors = {
    x: "261d28", w: "fff2e3", s: "e1c6c9", u: "aa899a", p: "f6a9b5",
    r: "ea7497", d: "ac385e", b: "503748", g: "ffced3"
};
const face = [
    "  xx      xx  ",
    "  xwx    xwx  ",
    "  xwpxxxxpwx  ",
    "  xwwwwwwwwx  ",
    " xwwwwwwwwwwx ",
    "xwwwwwwwwwwwwx",
    "xwwxxwwwwxxwwx",
    "xwwxxwwwwxxwwx",
    "xwppwwbbwwppwx",
    " xwwwwwwwwwwx ",
    "  xxsswwssxx  ",
    "    xxxxxx    "
];
const back = [
    "   xxxxxxxxx   ",
    " xxwwwwwwwwwx  ",
    "xwwwwwwwwwwwwx ",
    "xwwwwwwwwwwwwwx",
    "xwwwwwwwwwwwwwx",
    "xwwwwwwwwwwwwsx",
    " xwwsssssssssx ",
    "  xxxxxxxxxxx  "
];
const scarf = [
    " xddddddxrx    ",
    " xrrrrrprrrdx  ",
    "   ddddd drrrdx",
    "           xddx"
];

function draw(row, frame) {
    function put(x, y, ink) {
        if (x < 0 || x >= 36 || y < 0 || y >= 26) return;
        const pos = ((26 * row + y) * 288 + frame * 36 + x) * 4;
        pixels.writeUInt32BE(parseInt(colors[ink] + "ff", 16), pos);
    }
    function stamp(x, y, art) {
        art.forEach((line, j) => [...line].forEach((ink, i) => {
            if (ink !== " ") put(x + i, y + j, ink);
        }));
    }
    // Stroke a polyline with a one-pixel outline and a solid core.
    function stroke(points, color, radius = 1) {
        for (const r of [radius + 1, radius]) {
            for (let i = 1; i < points.length; i++) {
                const [x, y] = points[i - 1], [a, b] = points[i];
                const length = Math.max(Math.abs(a - x), Math.abs(b - y), 1);
                for (let n = 0; n <= length; n++) {
                    const cx = x + Math.round((a - x) * n / length);
                    const cy = y + Math.round((b - y) * n / length);
                    for (let u = -r; u <= r; u++) for (let v = -r; v <= r; v++)
                        if (Math.abs(u) + Math.abs(v) <= r + (r === 1 ? 1 : 0))
                            put(cx + u, cy + v, r === radius ? color : "x");
                }
            }
        }
    }
    function head(x, y, closed, tilt) {
        const art = face.slice();
        if (closed) {
            art[6] = "xwwwwwwwwwwwwx";
            art[7] = "xwxxxwwwwxxxwx";
        }
        if (tilt) {
            art[0] = "          xx  ";
            art[1] = " xxxx    xwx  ";
        }
        stamp(x, y, art);
    }
    function spark(x, y, ink) {
        stamp(x, y, [" " + ink, ink.repeat(3), " " + ink]);
    }
    const f = frame;
    const wave = [0, 1, 2, 1, 0, -1, -2, -1][f];
    if (row === 0) {
        const breath = [0, 0, 1, 1, 0, 0, 1, 1][f];
        stamp(14, 13 - breath, back);
        stamp(10, 17, scarf);
        head(5, 11 - breath, true, f === 4);
        stroke([[26, 17], [28, 19], [26, 21], [19 - breath, 21]], "s");
        stamp(7, 21, [" xxxxxxxx ", "xwwsxwwwsx", " xxxxxxxx "]);
        const z = ["gggg", "  g ", " g  ", "gggg"];
        stamp(18 + f % 3, 6 - f % 3, z);
        if (f % 3 === 2) spark(24, 1, "r");
        return;
    }
    // Legs on the far side alternate with the two nearest legs.
    const leap = row === 3;
    const sprint = row === 2;
    const lift = leap ? [0, 0, 3, 5, 6, 5, 3, 0][f] : sprint ? [0, 1, 2, 1, 0, 1, 2, 1][f] : f % 2;
    const compress = leap && (f === 0 || f === 7);
    const y = 11 - lift + (compress ? 2 : 0);
    const x = sprint ? 11 : 12;
    const feet = leap ? [[0, 0], [-1, 0], [-2, 1], [-3, 3], [-4, 4], [-3, 4], [-1, 1], [1, 0]]
        : sprint ? [[-5, 0], [-3, 1], [1, 2], [4, 2], [5, 0], [2, 1], [-1, 1], [-4, 0]]
        : [[-2, 0], [-1, 0], [0, 0], [1, 0], [2, 0], [1, 1], [0, 2], [-1, 1]];
    function paw(front, near) {
        const [dist, bend] = feet[leap ? f : (f + (near ? 0 : 4)) % 8];
        const sx = x + (front ? 2 : 11) + (near ? 0 : 2);
        const ex = sx + (front ? dist : -dist);
        const ey = 22 - (leap || sprint ? lift : 0) - bend;
        stroke([[sx, y + 5], [sx + (front ? 0 : 1), Math.min(ey - 1, y + 8)],
                [ex, ey], [ex - 1, ey]], near ? "w" : "u");
    }
    if (sprint) {
        stroke([[23, y + 3], [28, y + 1], [33, y + wave]], "s");
        if (f % 2 === 0) stamp(29, 19 - lift, ["rrr", "  pp"]);
    } else {
        stroke([[24, y + 3], [28, y + 2], [30, y - 3], [30 + wave, Math.max(2, y - 7)]], "w");
        if (leap && lift >= 3) spark(2, f % 2 ? 7 : 5, "r");
    }
    paw(true, false);
    paw(false, false);
    stamp(x, y, back);
    stamp(x + 12, y + 2, [" www", "wwww", " ww"]);
    paw(true, true);
    paw(false, true);
    // Overlap the shoulders where the front paws attach.
    stamp(x, y + 3, [" wwwwwwwwwwwww", " wwwwwwwwwwwww", " wwwwwwwwwwwww"]);
    const hx = sprint ? 2 : 4;
    const hy = y - (sprint ? 5 : 6);
    stamp(x - 1, y + 5, ["wwwwww", " www ", "  w  "]);
    stamp(hx + 4, hy + 9, scarf);
    if (wave > 0) stamp(hx + 14, hy + 9, ["  xxx", "prrrdx", " rddx"]);
    head(hx, hy, leap ? false : f === 5, f === 6);
}
for (let row = 0; row < 4; row++) for (let f = 0; f < 8; f++) draw(row, f);
process.stdout.write(pixels);
