// Winter post — held equipment. Run: node assets/ui/tools.cjs <output-folder>
// Each tool occupies its own transparent image, centred after supersampling.
const fs = require("node:fs");
const path = require("node:path");
const sharp = require("sharp");
const ink = "#12383C", dark = "#182D35", pine = "#19594F", brass = "#864322";
const red = "#C63E31", wine = "#822123", gold = "#EFC274", cream = "#FFF1C7";
const white = "#FFFBE7", blue = "#557281", silver = "#ADC8CF";
const repeat = (n,fn) => Array.from({length:n},(_,i)=>fn(i)).join("");
const g = (t,art) => `<g transform="${t}">${art}</g>`;
const p = (d,f,s="none",w=0) => `<path d="${d}" fill="${f}" stroke="${s}" stroke-width="${w}"/>`;
const l = (d,s,w) => p(d,"none",s,w);
const c = (x,y,r,f,s="none",w=0) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${f}" stroke="${s}" stroke-width="${w}"/>`;
const rect = (x,y,w,h,r,f,s="none",sw=0) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${f}" stroke="${s}" stroke-width="${sw}"/>`;
const paint = key=>"url(#"+key+")";
function gradient(key,colors,horizontal=false){
  return `<linearGradient id="${key}" x2="${horizontal?1:0}" y2="${horizontal?0:1}">${colors.split(" ").map((color,i,arr)=>
    `<stop offset="${i/(arr.length-1)}" stop-color="#${color}"/>`).join("")}</linearGradient>`;
}
const defs=[
  gradient("wool","F16745 C63E31 8B1E23"),
  gradient("cuff","FFFBE4 FFF1C7 A5CBD2"),
  gradient("iron","6E8991 344F5C 162D38"),
  gradient("pole","F3FFFF B9D4D7 7395A2",true),
  gradient("blade","FFA83A F7771C CF4620 E87D26"),
  gradient("edge","FDF0CD BECFD0 7399A8"),
  gradient("amber","FFC446 EF931E CD5B1F FFBE3F"),
  gradient("lacquer","F15B36 CC3629 861B20"),
].join("");
const snowflake=(x,y,r)=>g(`translate(${x} ${y}) scale(${r/40})`,
  repeat(6,i=>g("rotate("+i*60+")",l("M0 0V-40M-11-30 0-20 11-30",white,8.3))));
const bolt = (x,y,r=4)=>c(x,y,r,dark)+c(x-.7,y-1,r*.62,silver);
const hand=g("rotate(17 128 130)",
  p("M75 190Q29 174 21 103Q18 70 42 66Q63 61 78 93L80 79Q80 21 137 16Q210 9 211 78L203 181Q143 213 75 190Z",paint("wool"),ink,9)+
  p("M81 111Q101 130 94 160Q84 128 67 134Z",wine)+
  p("M83 181Q154 190 182 142Q206 104 201 51Q211 63 205 126L197 185 79 200Z",wine)+
  l("M40 119Q27 78 48 82Q58 84 64 98M97 81Q101 29 145 31", "#FFAD78",8)+
  l("M112 56Q122 43 136 43","#FC835B",3.5)+
  snowflake(145,96,45)+
  l("M76 152H201",gold,6)+
  l("M81 165l10-6 10 6 10-6 10 6 10-6 10 6 10-6 10 6 10-6 10 6 10-6",cream,4.2)+
  rect(56,173,159,60,16,paint("cuff"),ink,9)+
  repeat(6,i=>l(`M${76+i*24} 185v32`,"#AC936B",5.5))+
  l("M69 183H178",white,4));

// Narrow orange scoop with a steel edge and D-grip, seen from the ribbed side.
const shovel=g("translate(129 127) rotate(43)",
  rect(-12,-102,24,157,7,paint("pole"),ink,8)+
  l("M-5-73V21",white,4)+
  l("M-11-88Q-37-116-35-135H35Q34-114 11-88Z",ink,16)+
  l("M-12-91Q-30-111-34-131M13-92Q31-115 34-131",blue,6)+
  rect(-43,-150,86,23,10,paint("iron"),dark,7)+
  l("M-31-142H23",silver,4.5)+
  rect(-17,-96,34,22,5,paint("iron"),dark,6)+l("M-13-78H14",gold,4)+
  rect(-18,6,36,46,4,paint("blade"),brass,6)+bolt(0,21,5)+
  p("M-55 33Q0 42 55 33Q62 32 62 41L72 144H-72L-62 41Q-62 32-55 33Z",paint("blade"),ink,9)+
  p("M-55 44Q-44 61-47 124H-63ZM55 44Q44 64 47 123H63Z","#98361E")+
  l("M-49 44Q0 52 49 44",cream,5)+
  [-1,0,1].map(i=>l(`M${i*29} 61L${i*35} 111`,brass,8)+l(`M${i*29-3} 60L${i*35-3} 110`,gold,5)).join("")+
  p("M-71 124H71L74 147H-74Z",paint("edge"),ink,7)+
  l("M-62 130H62",white,4)+[-55,0,55].map(x=>bolt(x,136)).join(""));

// Twin tubular rails distinguish the broad hand-pushed blade from the single shovel shaft.
const rails="M58 150V49Q58 27 82 27H174Q198 27 198 49V150";
const blower=g("rotate(-9 128 134)",
  l(rails,ink,26)+l(rails,silver,12)+l("M55 115V50Q55 38 64 32M195 63V116",white,4)+
  rect(67,10,122,34,12,paint("iron"),ink,7)+
  rect(79,13,98,27,8,paint("lacquer"),dark,4)+l("M89 20H163","#FFA271",4)+
  l("M60 88H196",ink,13)+l("M60 87H196",silver,5)+
  [58,198].map(x=>rect(x-16,111,32,35,6,paint("iron"),ink,6)+rect(x-13,115,26,8,2,gold)).join("")+
  p("M22 131H234Q229 173 244 216L241 229H15L11 216Q28 165 22 131Z",paint("amber"),ink,9)+
  p("M26 148H230Q229 164 231 170H25Z","#DF761B")+
  l("M35 143H218",cream,6)+l("M24 196Q39 178 45 162M231 196Q217 177 211 162",brass,4)+
  [73,128,183].map(x=>l(`M${x} 158v36`,"#A9511F",8)+l(`M${x-3} 156v35`,gold,4)).join("")+
  p("M14 204H242L243 226H13Z",paint("edge"),ink,7)+l("M24 209H232",white,4)+
  [31,80,128,176,225].map(x=>bolt(x,216)).join(""));

// Red petrol blower: a bent discharge chute above a cutaway rotary intake.
const vacuum=
  l("M176 134 218 54H236",dark,19)+l("M178 132 219 55H234",silver,8)+
  l("M211 55H239",ink,23)+l("M211 51H236",blue,6)+
  p("M75 108Q83 68 74 61Q61 44 35 57L24 28Q59 8 92 23Q126 34 120 108Z",paint("lacquer"),ink,8)+
  p("M27 23 48 65 28 71 11 33Z",paint("iron"),ink,6)+
  l("M22 36 34 61",silver,4)+l("M46 33Q90 20 101 51",gold,6)+
  rect(68,81,60,26,7,paint("iron"),dark,6)+l("M78 89H117",silver,4)+
  rect(153,67,33,18,6,dark)+rect(125,79,77,66,8,paint("iron"),ink,7)+
  repeat(3,i=>l(`M144 ${93+i*12}H187`,silver,4.5))+
  p("M61 112H197Q222 112 228 138L235 193H79Z",paint("lacquer"),ink,8)+
  l("M125 123H195Q212 123 216 143",gold,6)+
  rect(121,138,108,17,4,cream,wine,4)+
  c(193,192,44,dark,ink,6)+c(193,192,31,paint("iron"),"#101E24",5)+
  c(193,192,21,paint("edge"),ink,5)+c(193,192,10,gold,brass,3)+
  p("M19 235V158Q20 107 72 105H115Q151 109 158 139V235Z",paint("lacquer"),ink,7)+
  c(79,176,65,paint("lacquer"),ink,8)+c(79,176,50,dark,brass,4)+
  repeat(4,i=>g(`translate(79 176) rotate(${i*90+35})`,
    p("M-8-5Q-28-29-11-45L9-44Q-7-34 7-7Z",paint("edge"),ink,2.5)+
    l("M-14-36Q-18-25-10-18",cream,3.5)))+
  c(79,176,14,gold,ink,5)+bolt(79,176,6)+
  l("M30 152Q44 121 79 119","#FFA875",5)+rect(15,230,143,11,4,blue,ink,5)+l("M26 234H141",silver,3);

async function render(art) {
  // The padded viewBox allows a diagonal grip or handle to exceed the drawing grid.
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="2048" height="2048" viewBox="-64 -64 384 384"><defs>${defs}</defs><g stroke-linecap="round" stroke-linejoin="round">${art}</g></svg>`;
  const { data, info } = await sharp(Buffer.from(svg)).ensureAlpha().raw().toBuffer({resolveWithObject:true});
  let x0=info.width, y0=info.height, x1=0, y1=0;
  for (let n=0;n<info.width*info.height;n++) {
    if(!data[4*n+3])continue;
    const x=n%info.width, y=Math.floor(n/info.width);
    x0=Math.min(x0,x); x1=Math.max(x1,x);
    y0=Math.min(y0,y); y1=Math.max(y1,y);
  }
  if(x0<1||y0<1||x1>=info.width-1||y1>=info.height-1)throw Error("Drawing exceeds viewBox");
  const icon=await sharp(data,{raw:info}).extract({left:x0,top:y0,width:x1-x0+1,height:y1-y0+1})
    .resize(470,470,{fit:"contain",background:"#00000000"}).png().toBuffer();
  return sharp(icon).extend({top:21,bottom:21,left:21,right:21,background:"#00000000"})
    .png({compressionLevel:9}).toBuffer();
}

async function build(out) {
  if(!out)throw Error("Usage: node assets/ui/tools.cjs <output-folder>");
  fs.mkdirSync(out,{recursive:true});
  const samples=[];
  const art={ Hand:hand, Shovel:shovel, Blower:blower, Vacuum:vacuum };
  let row=0;
  for(const [key,drawing] of Object.entries(art)){
    const buffer=await render(drawing);
    fs.writeFileSync(path.join(out,key+".png"),buffer);
    let x=16;
    for(const width of [128,64,32]){
      samples.push({input:await sharp(buffer).resize(width,width).png().toBuffer(),left:x,top:row*136+(136-width)/2});
      x+=width+20;
    }
    row++;
  }
  await sharp({create:{width:296,height:row*136,channels:4,background:"#F4DFB5"}})
    .composite(samples).png().toFile(path.join(out,"tools-preview.png"));
}
build(process.argv[2]).catch(err=>{console.error(err);process.exitCode=1;});
