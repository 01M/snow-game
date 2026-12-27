// Hand-drawn, transparent 256px cells. Keep the contour bold at HUD sizes.
const ink = "#143F42", pine = "#19594F", honey = "#EFC274", cream = "#FFF1C7";
const red = "#C63E31", brown = "#532B23", wine = "#862728", white = "#FFFBE4";
const paint = id => "url(#yrd" + id + ")";
const grad = (id, colors, x = 0) => '<defs><linearGradient id="yrd' + id + '" x1="0" y1="0" x2="' + x + '" y2="1">' + colors.map((color,i) => '<stop offset="' + i / (colors.length - 1) + '" stop-color="' + color + '"/>').join("") + '</linearGradient></defs>';
const style = (f,s,w) => 'fill="' + f + '" stroke="' + s + '" stroke-width="' + w + '"';
const p = (d,f,s="none",w=0) => '<path d="' + d + '" ' + style(f,s,w) + '/>';
const line = (d,s,w) => p(d,"none",s,w);
const rect = (x,y,a,b,r,f,s="none",w=0) => '<rect x="' + x + '" y="' + y + '" width="' + a + '" height="' + b + '" rx="' + r + '" ' + style(f,s,w) + '/>';
const dot = (cx,cy,r,f,s="none",w=0) => '<circle cx="' + cx + '" cy="' + cy + '" r="' + r + '" ' + style(f,s,w) + '/>';
const g = (t, ...items) => '<g transform="' + t + '" stroke-linecap="round" stroke-linejoin="round">' + items.join("") + '</g>';
const repeat = (n,f) => Array.from({ length:n },(_,i)=>f(i)).join("");
const star = (x,y,r,c) => g("translate("+x+" "+y+") scale("+r/20+")",p("M0-20Q2-3 16 0Q2 3 0 20Q-2 3-16 0Q-2-3 0-20",c));
const flake = (x,y,r,c) => g("translate("+x+" "+y+") scale("+r/22+")",repeat(6,i=>g("rotate("+60*i+")",line("M0 0V-20M-6-17L0-11L6-17",c,4.4))));

// Brass tongue buckles with dark saddle leather fed through their centres.
const buckle = x => g("translate("+x+" 0)",
  p("M-10 63H10V143Q0 156-10 143Z",paint("strap"),brown,4),
  line("M-6 69V104","#FFC17C",2),
  rect(-15,104,30,26,5,honey,brown,4),rect(-9,110,18,14,2,brown),
  line("M0 107V119",cream,4),dot(0,139,3,honey),line("M-10 108H8",cream,2)
);
const pack = g("translate(0 5)",
  grad("pack",["#FF8150",red,"#A82C2A"],0.36),
  grad("strap",["#EB9B52","#9B512E","#65362A"]),
  grad("pocket",["#5AB08C","#187063","#0A473F"],0.5),
  // Spade blade, ash shaft and socket peeking out behind the pack.
  g("rotate(15 203 65)",
    rect(193,58,16,132,5,honey,ink,6),
    p("M169 22Q201 10 233 22L230 64Q227 73 209 76L206 94H194L190 76Q170 73 169 61Z","#92B8B3",ink,7),
    p("M174 25Q199 16 229 25L225 56Q203 65 177 58Z","#DBECE2"),
    line("M174 25Q200 16 225 25",white,5),line("M201 65V36","#75A4A0",7),line("M204 55V32",cream,3)
  ),
  line("M83 47Q84 11 116 11Q149 11 147 49",ink,18),
  line("M83 47Q84 11 116 11Q149 11 147 49",honey,8),
  rect(10,128,215,92,22,wine,ink,7),
  rect(12,133,209,43,11,red,ink,5),line("M19 142H211","#FF8954",4),
  rect(34,48,165,193,39,paint("pack"),ink,8),
  p("M38 203Q116 216 195 203V219Q192 239 161 240H72Q43 238 38 219Z",paint("strap"),brown,4),
  p("M31 72Q34 36 68 33Q118 23 164 32Q196 35 202 68L205 96Q151 130 29 104Z",wine,ink,7),
  p("M29 70Q33 39 64 34Q115 25 162 33Q195 35 202 68L205 92Q107 115 28 92Z",paint("pack"),brown,4),
  line("M40 64Q44 46 68 43Q109 35 151 40","#FFAD75",5),
  line("M40 86Q112 102 194 86","#FB7750",3),
  buckle(63),buckle(167),
  dot(115,72,25,pine,brown,4),dot(115,72,22,pine,honey,3),flake(115,72,17,cream),
  rect(56,147,120,82,19,paint("pocket"),ink,6),
  p("M57 167Q57 148 75 148H155Q174 148 175 167V178L117 192L57 178Z","#29816B",ink,4),
  line("M66 164Q67 157 79 157H149","#69BE8D",4),
  rect(104,172,23,31,5,honey,brown,4),dot(115,188,4,brown),
  line("M71 211Q80 217 96 215","#459B7A",3)
);

const journal = g("translate(4 3) scale(1 .976) rotate(-12 128 128)",
  grad("leather",["#BB6941","#783A29","#4D241F"],0.7),
  grad("paper",[white,"#F5CF89","#D38E4F"]),
  grad("spine",["#8B442E","#472524","#3F2621"],1),
  // Page block is visible past the leather at the bottom and fore edge.
  rect(39,33,176,200,17,brown,ink,8),
  rect(42,25,168,197,14,paint("paper"),brown,4),
  line("M58 213H195M198 81V208","#C38449",3),
  line("M63 218H180",cream,2),
  p("M120 194L149 193L146 250L132 237L115 247Z",red,brown,4),
  line("M125 211L121 239","#FF8866",3),
  rect(33,18,169,188,15,paint("leather"),ink,7),
  rect(48,30,142,163,8,"none",honey,3),
  p("M60 18H49Q33 18 33 33V214Q39 205 60 205Z",paint("spine"),brown,4),
  line("M43 36V193","#D48455",4),line("M60 25V203",brown,4),
  [43,63,162,183].map(y=>rect(32,y,28,8,3,honey,brown,2)).join(""),
  // Foil stamp with two peaks, chisel-cut snow caps and a low sun.
  dot(123,103,47,"none",honey,3),
  dot(141,82,10,honey),
  p("M67 126L106 69L126 99L142 90L176 126Z",honey,brown,3),
  p("M74 123L105 83L96 109L108 100L119 123ZM125 123L144 99L141 111L157 123Z",brown),
  p("M91 94L106 70L123 96L109 90L104 97L101 90Z",cream),
  line("M83 130H160M105 138H140",honey,3),
  star(122,46,10,cream),star(95,168,6,honey),star(122,168,10,honey),star(149,168,6,honey),
  p("M213 127V158H166Q147 141 166 127Z","#AE6136",brown,5),
  line("M172 132H206","#F5B576",3),dot(174,143,10,honey,brown,3),dot(171,140,3,cream)
);

const wheel = x => g("translate("+x+" 209)",
  dot(0,0,31,"#8C542C",ink,6), dot(0,0,22,pine,honey,4),
  repeat(6,i=>g("rotate("+60*i+")",line("M0 0V-20",honey,4))),
  dot(0,0,10,honey,ink,4),dot(-2,-3,3,cream)
);
const shop = g("translate(0 0)",
  grad("canvas",["#FE7551",red,"#9A2425"]),
  grad("cotton",[white,cream,"#E0B071"]),
  grad("timber",["#F6B765","#B45F32","#7D3A2A"]),
  rect(35,67,17,88,4,honey,ink,6),rect(185,67,17,88,4,honey,ink,6),
  p("M191 162L220 127H242", "none",ink,15),
  line("M191 162L220 127H242",honey,6),
  // Parcel and a tiny decorated spruce on the counter.
  p("M58 140L74 122H62L80 98H71L94 70L117 98H108L126 122H115L130 140Z",pine,ink,5),
  line("M70 119L80 116L92 121L106 116L117 120",cream,4),
  dot(90,100,5,honey),dot(88,130,5,red),
  rect(127,107,49,37,5,red,brown,4),
  line("M129 117H174M151 108V140",honey,7),
  line("M151 106Q123 101 139 94Q148 93 151 106Q168 84 169 99Q167 107 151 106",honey,5),
  rect(33,139,171,68,8,paint("timber"),ink,8),
  line("M38 169H199M38 187H199","#783420",4),
  line("M40 173H196M40 191H197","#EA9A54",2),
  rect(21,135,192,17,6,cream,ink,5),
  rect(90,146,58,52,8,pine,brown,4),flake(119,171,19,cream),
  wheel(61),wheel(176),
  // Candy striped canopy, dipped valance and a soft lip of snow.
  p("M15 67L43 20Q46 13 57 13H181Q192 13 195 20L223 67Z",red,ink,8),
  repeat(7,i=>{
    const a=46+i*21,b=14+i*30;
    const f=paint(i%2?"cotton":"canvas");
    return p("M"+a+" 21h21L"+(b+30)+" 68h-30Z",f)+p("M"+b+" 64h30v10q-15 24-30 0Z",f,ink,3.5)
  }),
  line("M15 64H222",cream,3),
  p("M41 28Q40 14 59 14H175Q194 13 196 28Q192 38 178 31Q167 25 154 32Q144 39 134 30Q128 26 124 37Q121 44 116 35Q113 29 102 31Q94 36 82 30Q68 26 55 32Q46 34 41 28Z","#F3F7E6",ink,4),
  line("M56 21H142",white,4)
);

const coin = (x,y,r,angle) => g("translate("+x+" "+y+") rotate("+angle+") scale("+r/75+")",
  dot(0,6,74,"#B65D21",brown,6), dot(0,-2,73,paint("coin"),brown,5),
  dot(0,-2,58,paint("mint"),"#AE571C",4),
  line("M-64 6Q-68-48-18-65M48 41Q35 56 16 60",white,5),
  flake(1,2,48,"#B35B1D"),flake(0,-3,48,"#FFF2AE"),
  dot(0,-3,8,cream,"#B96B1B",3)
);
const coins = g("translate(0 0)",
  grad("coin",["#FFF5AD","#FFD050","#EB8E20","#FFDD6B"],0.48),
  grad("mint",["#CC721C","#FAAD22","#FFCB51"],0.68),
  repeat(4,i=>g("translate(11 "+(162-i*24)+")",
    rect(0,0,137,38,16,paint("coin"),brown,5),
    repeat(6,j=>line("M"+(13+j*10)+" 17v12","#BE621D",3))
  )),
  coin(101,89,72,-13),
  coin(156,147,85,14),
  star(211,35,28,brown),star(211,35,21,cream),
  star(236,59,11,honey),star(49,221,18,cream)
);

module.exports = [pack, journal, shop, coins];
