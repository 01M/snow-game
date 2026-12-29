// Run node postcard.cjs <dest.png> with sharp available. All drawings are local.
// The ticket lettering, stamp captions, numbers and actions stay live in Luau.
const sharp = require("sharp");
const path = require("node:path");
const fs = require("node:fs");
const repeat = (n, paint) => Array.from({length:n}, (_, i) => paint(i)).join("");
const dot = (x, y, r, c) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${c}"/>`;
const star = (x,y,s,c) => `<path transform="translate(${x} ${y}) scale(${s/12})" d="M0 -12Q1 -1 9 0Q1 1 0 12Q-1 1 -9 0Q-1 -1 0 -12" fill="${c}"/>`;
const gradient = (id, colors, horizontal=false) => `<linearGradient id="${id}" x2="${horizontal?1:0}" y2="${horizontal?0:1}">${colors.map((c,i)=>`<stop offset="${i/(colors.length-1)}" stop-color="${c}"/>`).join("")}</linearGradient>`;
const blueHour = gradient("blueHour",["#102E40","#245663","#C88761"]);
const defs = [
  gradient("paper",["#E7C691","#FFF2CA","#FFF6D9","#FAE8B7","#DFB67E"]),
  gradient("gold",["#B57533","#FDD681","#FEF2BE","#C38640","#A15C2C"]),
  gradient("fir",["#215052","#123F43","#0B303A"]),
  blueHour,
  gradient("prism",["#EEFDFF","#80DAF9","#2B71AD","#1C446F"]),
].join("");
function sprig() {
  const branch = `<path d="M0 0 Q26 5 65 -14" fill="none" stroke="#775132" stroke-width="3"/>
    ${repeat(13,i=>{
      const x=i*4+5, y=x*.13-x*x*.005;
      return [-1,1].map(side=>`<path d="M${x} ${y} q5 ${side*(8-i*.24)-3} ${11+i*.3} ${side*(14-i*.69)-4} q-6 ${side*3+2} -${11+i*.3} ${-side*(14-i*.69)+4}" fill="${["#163D37","#437059","#255040"][i%3]}"/>`).join("");
    })}`;
  return `<g>${branch}<g transform="rotate(87) scale(.87)">${branch}</g>
    <g transform="rotate(40) scale(.48)">${branch}</g>
    ${[[4,8],[12,3],[15,14]].map(([x,y])=>dot(x,y,6,"#903A26")+dot(x,y-1,5,"#D84B31")+dot(x-1,y-3,1.6,"#FFB471")).join("")}</g>`;
}
function ticket() {
  const shape = "M49 7H591Q594 39 630 42V182Q595 185 591 217H49Q45 185 10 182V42Q45 39 49 7Z";
  const motif = `<path d="M320 37C277 56 272 22 239 33Q208 47 185 40Q202 52 238 42C265 33 287 60 320 42" fill="#BA843C"/>
    <path d="M288 46Q259 48 248 61Q265 58 288 46M263 33Q253 19 232 21Q245 30 263 33" fill="#BA843C"/>
    ${dot(217,32,3,"#B67A31")}${dot(176,40,3,"#B67A31")}${star(298,30,11,"#A96C32")}`;
  return `<g stroke-linejoin="round">
    <path d="${shape}" transform="translate(0 4)" fill="#472C23" stroke="#482D24" stroke-width="6"/>
    <path d="${shape}" fill="url(#fir)" stroke="url(#paper)" stroke-width="7"/>
    <path d="${shape}" transform="translate(12 9) scale(.9625 .92)" fill="none" stroke="url(#gold)" stroke-width="3"/>
    <rect x="89" y="14" width="462" height="196" rx="3" fill="#723B29" stroke="#B48647" stroke-width="3"/>
    <rect x="92" y="13" width="456" height="195" fill="url(#paper)" />
    <rect x="98" y="19" width="444" height="182" fill="none" stroke="#AE763F" stroke-width="1.8"/>
    ${[0,1].map(side=>`<g transform="translate(${side*640} 0) scale(${side?-1:1} 1)">
      ${[0,1].map(bottom=>`<g transform="translate(0 ${bottom*224}) scale(1 ${bottom?-1:1})">
        <g transform="translate(111 32) scale(.88)">${sprig()}</g>
        ${motif}
        <path d="M36 89Q68 74 70 38Q92 86 50 83C37 82 46 59 53 70Q48 77 56 76Q69 66 65 58Q54 62 36 89" fill="#D9AA62"/>
        ${star(40,59,10,"#EEC982")}
      </g>`).join("")}
      ${dot(50,112,18,"#0C242A")}${dot(50,111,15,"url(#gold)")}${dot(50,111,8,"#593921")}${dot(50,113,6,"#202D2E")}
      <path d="M80 28V196" stroke="#F5D398" stroke-width="2" stroke-dasharray="4 4"/>
      ${repeat(13,i=>dot(92,29+i*14,3.2,"#243C39"))}
    </g>`).join("")}
    ${[35,189].map(y=>star(320,y,21,"#AD592C")+star(320,y,12,"#F7BB57")).join("")}
  </g>`;
}

function stamp(illustration) {
  const outline = "M9 9"+["h3a5.5 5.5 0 0 0 11 0h3","v3a5.5 5.5 0 0 0 0 11v3","h-3a5.5 5.5 0 0 0 -11 0h-3","v-3a5.5 5.5 0 0 0 0 -11v-3"].map(s=>s.repeat(14)).join("")+"Z";
  return `<path d="${outline}" transform="translate(0 4)" fill="#53351E" opacity=".55"/>
    <path d="${outline}" fill="url(#paper)" stroke="#9A6A41" stroke-width="1.5"/>
    <rect x="21" y="21" width="214" height="213" rx="1" fill="none" stroke="#876536" stroke-width="2"/>
    <rect x="26" y="26" width="204" height="156" fill="#255157"/>
    <svg x="26" y="26" width="204" height="156" viewBox="0 0 256 174" preserveAspectRatio="none" overflow="hidden">${illustration}</svg>
    <path d="M21 185H235" stroke="#977B4D" stroke-width="2"/>`;
}

function pine(x,y,h,c) {
  return `<path transform="translate(${x} ${y}) scale(${h/100})" fill="${c}" d="M0 -100L16 -63L9 -65L24 -37L15 -40L33 -8L4 -11V0H-4V-11L-31 -9L-15 -40L-24 -37L-9 -65L-17 -63Z"/>`;
}
function valley(shade = true) {
  // Carry the houses below the snow line in the large print.
  const wall = shade ? "M-36 0V-37L0 -66L36 -37V0Z" : "M-36 32V-38L0 -71L36 -38V32Z";
  return `<g>
    <rect x="4" y="4" width="1016" height="248" fill="url(#blueHour)"/>
    ${repeat(68,i=>dot(i*193%1012+5,i*i*73%130+10,i%3+1,"#E8D6AD"))}
    ${dot(665,89,57,"#FFF0C8")}${dot(649,81,49,"#224655")}
    <path fill="#387083" d="M4 221L200 134L313 180L483 92L539 158L677 119L782 39L874 126L1002 50L1020 70V252H4Z"/>
    <path fill="#ABCBC9" d="M370 151L483 92L539 158L495 129L501 147L462 119ZM658 131L782 39L874 126L817 95L824 118L777 76L734 118L748 97ZM904 107L1002 50L1020 70V85L993 72Z"/>
    <path fill="#224C5B" d="M4 218Q180 116 460 192T815 168L1020 116V252H4Z"/>
    ${repeat(36,i=>pine(i*28+10,231+Math.sin(i)*18,36+(29*i%83),"#173F46"))}
    <path fill="#B3CBBD" d="M4 202C320 173 560 253 760 208S940 195 1020 177V252H4Z"/>
    ${[0,1,2].map(i=>`<g transform="translate(${655+i*80} ${211-i*9}) scale(${i===1?.78:.97})">
      <path fill="#683E2E" d="${wall}"/><path d="M-46 -32L0 -74L45 -32" fill="none" stroke="#F5EBD1" stroke-width="10"/>
      <path fill="#FDCF66" d="M-23 -26H-10V-11H-23ZM9 -26H22V-11H9ZM-6 -49H6V-37H-6Z"/>
      ${shade ? "" : `<path d="M-16.5 -26V-11M15.5 -26V-11M-23 -19H-10M9 -19H22M0 -49V-37" stroke="#89442B" stroke-width="1.5"/>
        <path d="M-25 -10H-8M7 -10H24" stroke="#F5EBD1" stroke-width="2.5"/>`}</g>`).join("")}
    <path fill="#32606D" d="M4 187Q427 231 577 210T1020 236V252H4Z"/>
    ${[566,599,872,915,975].map((x,i)=>pine(x,243,122+(i*43)%115,"#0D3138")).join("")}
    ${[498,569,873,920].map((x,i)=>star(x,45+i%3*29,14,"#FFDB79")).join("")}
    ${shade ? '<rect x="4" y="4" width="1016" height="248" fill="url(#shade)"/>' : ""}
  </g>`;
}
function crystal(){
  return `<g transform="translate(96 112) scale(.94)" stroke-linejoin="round">
    ${repeat(28,i=>`<path transform="rotate(${i*360/28})" d="M0 -94V-56" stroke="#DCC995" stroke-width="2" opacity=".45"/>`)}
    <path fill="#307EAF" stroke="#1D3546" stroke-width="10" d="M0 -91L52 -40L42 41L-4 84L-52 33L-55 -28Z"/>
    <path fill="url(#prism)" stroke="#E0F6F6" stroke-width="5" d="M0 -91L52 -40L42 41L-4 84L-52 33L-55 -28Z"/>
    <path fill="#FFF" d="M0 -91L-21 -27L-55 -28Z"/>
    <path fill="#3186B8" d="M0 -91L21 -38L52 -40Z"/>
    <path fill="#6CBFEF" d="M52 -40L21 -38L15 34L42 41Z"/>
    <path fill="#254770" d="M-4 84L-20 24L-52 33Z"/>
    <path fill="#C7EEFC" d="M-21 -27L-55 -28L-20 24Z"/>
    <path fill="none" d="M0 -91L21 -38L15 34L-4 84L-20 24L-21 -27L21 -38M-20 24L15 34" stroke="#E1FBFF" stroke-width="3"/>
    ${star(-38,-41,33,"white")}${star(63,35,21,"#FFDD86")}${star(81,15,9,"#FAEBBD")}</g>`;
}
function badge(){
  return `<g transform="translate(96 112)">
    <path d="M0 -99L83 -66V46Q83 79 0 101Q-83 79 -83 46V-66Z" fill="url(#fir)" stroke="url(#gold)" stroke-width="10"/>
    <path d="M0 -86L72 -58V43Q72 70 0 89Q-72 70 -72 43V-58Z" fill="none" stroke="#FFDBA3" stroke-width="3" stroke-dasharray="4 4"/>
    <g transform="translate(0 -9)">
    ${repeat(8,i=>`<g transform="rotate(${i*45}) scale(${i%2?.71:1})"><path d="M0 -65L17 -14L0 0L-17 -14Z" fill="url(#gold)"/><path d="M0 -65L17 -14L0 0Z" fill="#BD7836"/></g>`)}
    </g>${star(-44,41,12,"#FFF8D5")}${star(44,41,12,"#FFF8D5")}
  </g>`;
}
async function render(output) {
  if (!output || !output.endsWith(".png")) throw Error("Pass a .png path");
  const stamps = require("./stamp-art.cjs"), tools = require("./yard-art.cjs");
  if(stamps.length!==4 || tools.length!==4) throw Error("Need four stamps and four inventory illustrations");
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024"><defs>${defs}
    <linearGradient id="shade"><stop stop-color="#14333D"/><stop offset=".36" stop-color="#14333D" stop-opacity=".92"/><stop offset=".7" stop-color="#14333D" stop-opacity="0"/></linearGradient></defs>
    ${stamps.map((s,i)=>`<g transform="translate(${i*256} 0)">${stamp(s)}</g>`).join("")}
    ${tools.map((s,i)=>`<g transform="translate(${i*256} 256)">${s}</g>`).join("")}
    <g transform="translate(0 512)">${ticket()}</g>
    <g transform="translate(640 512)">${crystal()}</g>
    <g transform="translate(832 512)">${badge()}</g>
    <g transform="translate(0 768)">${valley()}</g>
  </svg>`;
  const pixels = await sharp(Buffer.from(svg),{density:144}).resize(1024).ensureAlpha().raw().toBuffer();
  // Small, seeded print grain breaks up the flat ink without adding a repeating texture.
  let seed=3701;
  for(let i=0;i<pixels.length;i+=4){
    seed=(Math.imul(seed,1664525)+1013904223)>>>0;
    const ink=((seed>>>24)-127)/16;
    if(pixels[i+3])for(let j=i;j<i+3;j++)pixels[j]=Math.min(255,Math.max(0,pixels[j]+ink));
  }
  fs.mkdirSync(path.dirname(output),{recursive:true});
  await sharp(pixels,{raw:{width:1024,height:1024,channels:4}}).png().toFile(output);
}
if (require.main === module) render(process.argv[2]).catch(err=>{console.error(err);process.exitCode=1;});
module.exports = { valley: () => `<defs>${blueHour}</defs>${valley(false)}` };
