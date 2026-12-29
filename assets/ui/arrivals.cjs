// node assets/ui/arrivals.cjs <out> writes previews and six upload plates.
const fs = require("node:fs");
const path = require("node:path");
const sharp = require("sharp");
const { dusk } = require("./interiors.cjs");
const { valley } = require("./postcard.cjs");

const tile = 1024, gutter = 4;
const step = tile - 2 * gutter;
const width = 3 * step;

async function panorama(out, name, art, x, y, w, h) {
  const height = Math.round(width * h / w);
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}"
    viewBox="${x} ${y} ${w} ${h}" preserveAspectRatio="xMidYMid slice"
    stroke-linejoin="round" stroke-linecap="round">${art}</svg>`;
  // Rasterize the whole vector once. Both sides of an internal seam sample
  // real neighbouring pixels. Only the two outer edges need extension.
  const {data, info} = await sharp(Buffer.from(svg), {density:144})
    .resize(width, height)
    .removeAlpha()
    .extend({left:gutter, right:gutter, extendWith:"copy"})
    .raw().toBuffer({resolveWithObject:true});
  const save = (left, span, file) => sharp(data, {raw:info})
    .extract({left, top:0, width:span, height})
    .png().toFile(path.join(out, file));
  await save(gutter, width, name + ".png");
  for (let i=0; i<3; i++) {
    await save(i * step, tile, `plates/${name}${i+1}.png`);
  }
}

async function main(out) {
  if (!out) throw Error("Pass an output directory");
  fs.mkdirSync(path.join(out, "plates"), {recursive:true});
  await panorama(out, "House", dusk(), 4, 3, 744, 202);
  await panorama(out, "Lobby", valley(), 8, 8, 1008, 240);
}
if (require.main === module) main(process.argv[2]).catch(err=>{console.error(err);process.exitCode=1;});
