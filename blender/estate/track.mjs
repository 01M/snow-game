// node blender/estate/track.mjs OUTPUT_DIRECTORY (Node 22+)
// Opaque albedo for the existing Driveway snow mesh. Top-down UV span is
// 12 x 52 studs, including a stud of untouched snow at both ends of the route.
import { mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { crc32, deflateSync } from 'node:zlib';

const out = process.argv[2];
if (!out) throw Error('Expected an output directory');
const width = 256, height = 1024;
const stride = 1 + width * 3;
const pixels = Buffer.alloc(height * stride);
const { abs, sin, cos, max, min, round } = Math;
const fade = (v, lo, hi) => min(1, max(0, (v - lo) / (hi - lo)));
let seed = 73;
function grain() {
    seed = (1664525 * seed + 1013904223) >>> 0;
    return seed / 4294967296 - .5;
}

function track(x, z) {
    // Shared gentle steering movement. Right and left wheels start at different phases.
    const side = Math.sign(x);
    const u = x - side * 2 - .073 * sin(.51 * z) - .035 * cos(.29 * z) + .016 * grain();
    const d = abs(u);
    if (d > .98) return 0;
    const edge = .61 + .023 * sin(7 * z + side) + .03 * grain();
    const bed = 1 - fade(d, edge, edge + .19);
    const shoulder = 1 - fade(abs(d - edge), .02, .108);
    // Staggered V lugs, two narrow centre ribs and deep water channels.
    const pitch = (z - d * .52 + .044 * Math.sign(u)) / .44 + side * .25;
    const lug = fade(abs(pitch - round(pitch)), .061, .19);
    const rib = fade(abs(d - .08), .02, .046);
    const channel = fade(abs(d - .236), .025, .058);
    const tread = (d < .18 ? rib : lug) * channel * (1 - fade(d, edge - .075, edge));
    // Fresh powder interrupts short stretches of the imprint.
    const powder = fade(sin(z * 1.12 + x) + cos(z * .65 - x * 2) + .42 * sin(8 * u + 2 * z), .85, 2.45);
    const ends = fade(z, -.65, .25) * fade(50 - z, .1, .95);
    return ends * (10 * bed + 15 * shoulder + 35 * tread) * (1 - powder * .83 + grain() * .24);
}

for (let row = 0; row < height; row++) {
    for (let col = 0; col < width; col++) {
        const x = ((col + .5) / width - .5) * 12;
        const z = (row + .5) / height * 52 - 1;
        const shade = track(x, z);
        const white = 252 + grain() * 5 + sin(x * 2 + z) + cos(x * 8 - z * 3);
        const p = row * stride + 1 + col * 3;
        pixels[p] = min(255, round(white - shade));
        pixels[p + 1] = min(255, round(white - .83 * shade));
        pixels[p + 2] = min(255, round(white - .59 * shade));
    }
}

function word(n) {
    const b = Buffer.alloc(4);
    b.writeUInt32BE(n);
    return b;
}
function chunk(type, data) {
    const body = Buffer.concat([Buffer.from(type), data]);
    return Buffer.concat([word(data.length), body, word(crc32(body))]);
}
mkdirSync(out, { recursive: true });
writeFileSync(join(out, 'DrivewayTread.png'), Buffer.concat([
    Buffer.from('89504e470d0a1a0a', 'hex'),
    chunk('IHDR', Buffer.concat([word(width), word(height), Buffer.from([8, 2, 0, 0, 0])])),
    chunk('IDAT', deflateSync(pixels, { level: 9 })),
    chunk('IEND', Buffer.alloc(0)),
]));
