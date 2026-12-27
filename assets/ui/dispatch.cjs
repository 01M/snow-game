// From assets/ui, run node dispatch.cjs <output.png> with sharp installed.
const fs = require("node:fs");
const path = require("node:path");
const sharp = require("sharp");

async function buildAtlas(output) {
  if (!output || !output.endsWith(".png")) throw new Error("Specify a PNG destination");
  const source = path.join(__dirname, "dispatch.svg");
  const { data, info } = await sharp(source).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  const { width, height, channels } = info;
  if (width !== 1024 || height !== 1024 || channels !== 4) throw new Error("Unexpected dimensions");
  const populated = new Set();
  for (let i = 0; i < width * height; i++) {
    // Preserve white even in fully transparent pixels to avoid dark fringes when sampling.
    const p = 4 * i;
    data[p] = data[p + 1] = data[p + 2] = 255;
    if (!data[p + 3]) continue;
    const x = i % width;
    const y = Math.floor(i / width);
    const cell = Math.floor(x / 128) + 8 * Math.floor(y / 128);
    const u = x % 128, v = y % 128;
    if (u < 3 || u >= 125 || v < 3 || v >= 125) throw new Error("Insufficient gutter at cell " + cell);
    populated.add(cell);
  }
  if (populated.size !== 63 || populated.has(21)) throw new Error("Only the Robux cell should be empty");
  fs.mkdirSync(path.dirname(output), { recursive: true });
  await sharp(data, { raw: { width, height, channels } }).png({ compressionLevel: 9 }).toFile(output);
}

buildAtlas(process.argv[2]).catch(error => {
  console.error(error);
  process.exitCode = 1;
});
