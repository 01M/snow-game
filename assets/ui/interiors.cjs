// Two original, type-free winter letterpress sheets. Usage: node interiors.cjs <output directory>
const fs = require("node:fs");
const path = require("node:path");
const sharp = require("sharp");
const souvenirs = require("./souvenirs.cjs");
const out = process.argv[2];
const rep = (n, f) => Array.from({length:n},(_,i)=>f(i)).join("");
const group = (t, content) => `<g transform="${t}">${content}</g>`;
const at = (x,y,art) => group(`translate(${x} ${y})`,art);
const turn = (a,art) => group(`rotate(${a})`,art);
const circle = (x,y,r,c,s="none",w=1) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${c}" stroke="${s}" stroke-width="${w}"/>`;
const p = (d,c,s="none",w=1) => `<path d="${d}" fill="${c}" stroke="${s}" stroke-width="${w}"/>`;
const line = (d,c,w=1) => p(d,"none",c,w);
const grad = (id,colors,h=false) => `<linearGradient id="${id}" x2="${h?1:0}" y2="${h?0:1}">`+
  colors.map((c,i)=>`<stop offset="${i/(colors.length-1)}" stop-color="${c}"/>`).join("")+"</linearGradient>";
const size = 1024;
let seed;
function rng(){seed=(Math.imul(seed,1664525)+1013904223)>>>0; return seed/4294967296;}
async function render(name,art){
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" stroke-linecap="round" stroke-linejoin="round">${art}</svg>`;
  const pixels = await sharp(Buffer.from(svg),{density:216}).resize(size).ensureAlpha().raw().toBuffer();
  seed=9001;
  for(let i=0;i<pixels.length;i+=4){
    const n=(rng()-.5)*16;
    if(pixels[i+3]) for(let j=i;j<i+3;j++) pixels[j]=Math.min(255,Math.max(0,pixels[j]+n));
  }
  fs.mkdirSync(out,{recursive:true});
  await sharp(pixels,{raw:{width:size,height:size,channels:4}}).png().toFile(path.join(out,name+".png"));
}
async function main(){
  await render("souvenirs",souvenirs.map((art,i)=>at(i%4*256,Math.floor(i/4)*256,art)).join(""));
  if(process.argv[3]!=="souvenirs") await render("winter-press",press());
}
if (require.main === module) main().catch(err=>{console.error(err);process.exitCode=1;});

// Printer's ornaments. Leave the lettering to the game's localization.
const tea="#75412b", red="#af3828", cream="#fff4c9", gilt="#eeb85f", navy="#16373f";
function holly(){
  const leaf = p("M0 0Q34 -26 27 -42Q56 -35 65 -54Q78 -43 112 -52Q92 -34 96 -21Q75 -24 71 -5Q53 -10 49 9Q30 -5 0 0","url(#leaf)","#154436",4)+
    line("M2 0L94 -44M33 -16L38 -33M51 -23L67 -17M71 -33L73 -42","#91ad64",3);
  const branch = line("M0 0Q64 -2 140 -25","#764324",5)+rep(14,i=>
    at(i*9,-(i*i*.12),line("M-1 0L28 -24M-1 0L32 12",i%2?"#175042":"#327159",5)));
  return at(64,87,turn(25,branch)+turn(-4,branch)+turn(141,group("scale(.45)",branch))+
    turn(-90,group("scale(.5)",branch))+turn(-23,group("scale(.84)",leaf))+turn(44,leaf)+
    turn(169,group("scale(.52)",leaf))+
    [[-14,-10],[14,-19],[27,8],[0,14]].map(([x,y])=>circle(x,y,16,"url(#berry)","#71251f",3)+circle(x-6,y-6,4,cream)).join(""));
}
function rosette(){
  const rim=rep(24,i=>turn(i*15,circle(0,-90,20,"url(#redWax)","#86251f",2)));
  return at(128,128,circle(0,4,108,"#6e3328","#5a3021",6)+rim+
    circle(0,0,96,"url(#redWax)","#70241c",4)+circle(0,0,85,"#9d2b22","#ff9662",3)+
    circle(0,3,75,"url(#redWax)","#731a1b",4)+
    rep(6,i=>turn(i*60,line("M0 0V-58M-16 -47L0 -33L16 -47M-9 -23L0 -15L9 -23",cream,7)+circle(0,-59,5,gilt)))+
    circle(0,0,9,gilt,cream,3));
}
function prize(){
  return at(128,103,[-1,1].map(k=>group(`scale(${k} 1)`,
    p("M0 14L46 11L97 134L59 119L34 144L-3 36Z","url(#redWax)",tea,6)+line("M49 50L77 118M22 69L41 123",gilt,4))).join("")+
    circle(0,1,93,"url(#gold)",tea,7)+circle(0,0,82,"#7c431d",cream,3)+
    circle(0,0,74,"url(#pine)",tea,4)+rep(30,i=>turn(i*12,circle(0,-77,2.5,gilt)))+
    rep(5,i=>turn(i*72,p("M-22 -31L0 -72L22 -31L0 0Z","#ffc04d",tea,4)+p("M0 -68L-21 -29L0 0Z",cream)+p("M0 0L20 -32L36 -12Z","#cc6927")))+
    circle(0,0,10,"url(#gold)",tea,3));
}
function postmark(){
  return at(107,127,turn(-14,circle(0,0,93,"none",red,8)+circle(0,0,81,"none",red,3)+
    rep(12,i=>turn(i*10-55,circle(0,-68,3,red)))+
    rep(9,i=>turn(i*11-44,circle(0,68,3,red)))+
    line("M-63 22L-34 -18L-21 -4L7 -47L51 15L65 23H-63ZM-34 15L-22 -5M-7 -25L4 -12L11 -21L20 -13M-39 43H37",red,6)+
    rep(4,i=>at(75,-27+i*16,line("M0 0Q14 -9 30 0T59 0",red,5)))));
}
function border(){
  const corner = p("M0 0H34Q19 1 18 10T10 18Q2 19 0 34Z","#bf8745")+
    line("M42 0Q31 3 26 16T11 26T0 42M24 9Q12 6 13 13Q15 18 24 9","#9f6830",1.7)+circle(6,6,2.8,cream);
  return `<rect x="6" y="5" width="452" height="166" rx="4" stroke="#b27a3e" stroke-width="1.7" fill="none"/>
    <rect x="10" y="9" width="444" height="158" rx="2" stroke="#bc9653" stroke-width="1" fill="none"/>`+
    at(7,6,corner)+at(457,6,group("scale(-1 1)",corner))+at(457,170,turn(180,corner))+at(7,170,group("scale(1 -1)",corner));
}
function flourish(){
  const half = p("M11 0Q42 -9 65 -4T117 0Q70 10 11 0","#b88942")+
    line("M32 0C70 -26 90 -12 81 -8Q76 -6 76 -12M12 0C26 14 68 19 64 8Q62 3 56 11M10 -3Q36 -26 44 -19Q43 -14 26 -12","#965524",2.2)+circle(94,9,3,"#b88942");
  return at(124,32,half+turn(180,half)+p("M0 -15L10 0L0 15L-10 0Z","url(#gold)",tea,2));
}

function vista(dark, shade = true){
  const tree=(x,y,h)=>group(`translate(${x} ${y}) scale(${h/100})`,
    p("M-3 0V-19H3V0","#66372a")+rep(3,i=>at(0,-i*22,group(`scale(${1-i*.15})`,
    p("M-36 -8L0 -76L36 -8L16 -14L0 -7L-11 -13Z","#184749")+
    p("M-29 -22L0 -76L29 -22L11 -34L4 -23L-10 -30Z","#fffbe1")+
    p("M0 -76L29 -22L11 -34L4 -23L-1 -26L8 -42","#a4cacc")))));
  const cabin = (x,y,s)=>group(`translate(${x} ${y}) scale(${s})`,
    p("M-43 0V-44L0 -80L42 -44H96V0Z","#aa5030","#552d22",4)+
    p("M45 -2V-41H96V-2Z","#823922")+rep(4,i=>line(`M-42 -${i*9+4}H95`,"#582e25",2))+
    at(0,shade?0:-12,p("M47 -71V-96H62V-71","#ac5933",tea,3)+line("M45 -96H64",cream,6))+
    p("M-54 -39L0 -87H66L108 -39H49L0 -78Z","#254349","#633325",4)+
    p("M-56 -43L0 -92H67L109 -43L94 -48L69 -42L52 -46L0 -84Z","#f9f3d8")+
    line("M-54 -41L0 -86L51 -41",cream,9)+circle(0,-52,9,gilt,tea,4)+
    rep(4,i=>at(-30+i*34,-29,p("M0 0H18V21H0Z","#ffcd65","#572b1f",4)+
    line("M9 1V19M0 10H18",tea,2)+line("M-2 22H20",cream,4)))+
    at(0,shade?0:-12,p("M41 -99Q22 -111 47 -114T87 -126Q93 -109 69 -109Q53 -110 60 -99","#fff4cc88")));
  return `<g clip-path="url(#field)">`+
    p("M0 0H752V208H0Z",dark?"url(#dusk)":"url(#noon)")+
    circle(492,61,40,"#fff5bc")+
    rep(56,()=>circle(rng()*752,rng()*112,rng()*1.7+.5,"#fffbdf"))+
    rep(7,i=>at(i*125,135,group(`scale(${.6+rng()*.52})`,
      p("M-139 0L-53 -50L-44 -45L0 -101L12 -98L61 -41L76 -51L158 0Z","#487a8a")+
      p("M-121 -11L-50 -54L-45 -45L3 -108L43 -60L15 -67L7 -49L2 -78L-45 -27L-51 -44Z","#fff4d4")+
      p(shade?"M3 -108L26 -79L68 -27L34 -49L19 -62":"M3 -108L43 -60L68 -27L34 -49L19 -62","#a3c7ce"))))+
    p("M0 117Q108 98 239 122T495 110T752 108V208H0Z","#4b7780")+
    rep(95,i=>at(i*8,126+Math.sin(i*.2)*8,p(`M-8 4L0 -${rng()*22+8}L12 7`,"#315864")))+
    p("M0 139Q100 98 320 138Q490 144 638 115L752 117V208H0Z","#9cc6cf")+
    rep(10,i=>tree(i*87,167,rng()*64+50))+
    p("M0 128Q145 151 308 140T752 153V208H0Z","#fff5d9")+
    (dark?cabin(510,160,.88)+tree(612,177,116)+tree(668,182,162)+tree(723,182,108):"")+
    p("M0 175Q142 149 292 175T641 159T752 163V208H0Z","#b4d8de")+
    p("M0 182Q114 135 321 183Q450 197 545 177Q681 147 752 186V208H0Z","#fffbe7")+
    tree(28,189,154)+tree(102,179,119)+tree(167,174,84)+tree(700,193,114)+tree(754,189,189)+
    p("M0 199Q134 172 370 201Q655 169 752 193V208H0Z","#93bccd")+
    (dark && shade?'<path fill="url(#fadeInk)" d="M0 0H752V208H0Z"/>':"")+"</g>";
}

const duskDefs = `${grad("dusk",["#154450","#458595","#f7ca8e"])}
    <clipPath id="field"><rect width="752" height="208"/></clipPath>`;

function dusk() {
  // Freeze the RNG state at the start of the original atlas's evening scene.
  seed = 1150315094;
  return `<defs>${duskDefs}</defs>${vista(true, false)}`;
}
module.exports = { dusk };

function press(){
  seed=20408;
  const [roof,wood]=require("./chalet-mail.cjs");
  const defs=`<defs>
    ${grad("pine",["#1a7460","#133742"])}
    ${grad("redWax",["#fc7747","#ac241d","#7f2022"])}
    ${grad("berry",["#ff8b51","#a4201b"])}
    ${grad("leaf",["#86a95f","#387054","#224e43"])}
    ${grad("gold",["#f4ba52","#ffedac","#cb7932","#f7c863"])}
    ${grad("noon",["#5b9eb7","#f8e9c1"])}
    ${duskDefs}
    <linearGradient id="fadeInk" x2="1" y2="0"><stop stop-color="${navy}"/><stop offset=".39" stop-color="${navy}" stop-opacity="0"/></linearGradient>
    <clipPath id="paper"><rect width="256" height="256"/></clipPath>
  </defs>`;
  const tape=p("M7 10L242 6L238 16L248 22L238 33L248 46L237 55L244 71L11 74L17 62L7 56L15 43L8 33L16 20Z","#eed8a6","#c0995e",2)+
    rep(13,i=>line(`M${12+i*17} 12l10 56`,"#ffedc3",1.5));
  const corner=p("M9 122V28Q9 9 28 9H122L105 26Q74 22 72 51L52 72Q24 74 26 104Z","url(#gold)",tea,5)+
    line("M16 92V28Q16 17 29 17H90",cream,3)+circle(38,38,12,"#bd7533",tea,3)+circle(34,34,4,cream);
  const grain='<g clip-path="url(#paper)">'+
    rep(850,()=>line(`M${rng()*256} ${rng()*256}l${rng()*6-3} ${rng()*5-2.5}`,rng()<.5?"#88513044":"#fffeeebe",rng()*1.3+.35))+
    rep(190,()=>circle(rng()*256,rng()*256,1+rng()*9,"#98613d08"))+'</g>';
  return defs+roof+at(0,160,wood)+at(512,160,group("scale(.51 .923)",vista(false)))+
    at(0,352,postmark())+at(256,352,rosette())+at(512,352,prize())+at(768,352,holly())+at(768,512,tape)+
    at(0,608,vista(true))+at(768,608,grain)+at(0,824,border())+at(480,824,flourish())+at(768,872,corner)+
    at(480,900,`<rect x="6" y="5" width="236" height="84" rx="6" stroke-dasharray="6 5" fill="none" stroke="#8f552b" stroke-width="2"/>`);
}
