// Winter post. Each vignette paints a 256 x 174 window, leaving type and paper to the compositor.
const path = (fill, d, stroke = "none", width = 1) =>
  `<path fill="${fill}" d="${d}" stroke="${stroke}" stroke-width="${width}"/>`;
const line = (stroke, width, d) => path("none", d, stroke, width);
const dot = (x,y,r,color) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${color}"/>`;
const rect = (x,y,w,h,r,color) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${color}"/>`;
const group = (transform, content) => `<g transform="${transform}">${content}</g>`;
const repeat = (n, fn) => Array.from({length:n}, (_,i)=>fn(i)).join("");
const paint = key => `url(#sta${key})`;
const gradient = (key, colors, radial=false) => {
  const kind = radial ? "radialGradient" : "linearGradient";
  return `<${kind} id="sta${key}" ${radial?'':'x2="0" y2="1"'}>${colors.split(" ").map((c,i,arr)=>
    `<stop offset="${i/(arr.length-1)}" stop-color="#${c.slice(0,6)}" stop-opacity="${c.length===8?parseInt(c.slice(6),16)/255:1}"/>`).join("")}</${kind}>`;
};
const paper="#FFF1C7", snow="#FFFCDF", gold="#EFC274", pine="#143F42", shadow="#102F3A";
const puff = (x,y,r,key) => dot(x,y,r,paint(key));
const glint = (x,y,r,c=paper) => group(`translate(${x} ${y}) scale(${r/10})`, path(c,"M0 -12 Q1 -1 9 0 Q1 1 0 12 Q-1 1 -9 0 Q-1 -1 0 -12Z"));
function flurries(n, color, seed=0) {
  return repeat(n, i=>dot((i*83+seed*19)%256, (i*57+i*i*7+seed*31)%175, [1.4,.85,1.1,2.1,.9][i%5],color));
}
const tree = (x,y,s,light="#267273",dark=pine,cap="#DEEBE2") =>
  group(`translate(${x} ${y}) scale(${s})`,
    path(dark,"M-3 0v-18h6V0ZM0-108 -17-70l7-2-16 28 10-2-18 32 26-5 8 6 12-7 19 5-16-30 10 3-15-30 7 2Z")+
    path(light,"M0-108 -17-70 -9-72 -26-44 -16-47 -34-14 -6-25 0-37Z")+
    path("#76A5BB","M0-110 -17-74 -9-76 -25-49 -15-51 -31-23 -9-29 0-25 7-31 28-25 16-51 24-48 10-74 17-72Z")+
    path(cap,"M0-110 -17-75 -7-81 -2-78 3-83 14-76ZM-8-75 -24-50 -12-56 -8-54 1-61 14-55 22-51 10-74 6-76 2-72 -4-76ZM-13-49 -31-24 -17-32 -11-31 -2-37 3-33 8-37 27-27 15-49 7-48 2-53 -5-47Z"));
function scene(id,defs,painting){
  return `<defs><clipPath id="sta${id}"><rect width="256" height="174"/></clipPath>${defs}</defs><g clip-path="${paint(id)}" stroke-linecap="round" stroke-linejoin="round">${painting}</g>`;
}
// Lit chalet. Split planes, deep eaves, and a striped canvas valance on the shop front.
const shop = scene("Shop",
  gradient("Dusk","1A3F60 457498 FFA975")+
  gradient("Window","FFFEAD FFD161 F68A35")+
  gradient("Heat","FFC75BFA FF9D2D70 FF872200",true),
  rect(0,0,256,174,0,paint("Dusk"))+
  dot(201,31,17,paper)+
  path("#58819D","M-8 30 14 42 44 13 76 52 91 41 141 86 183 37 192 48 225 16 271 66V128H-8Z")+
  path("#BCD4D9","M-4 32 16 42 44 13 77 52 62 45 50 31 47 40 38 34 9 65ZM152 75 183 37 191 49 225 16 267 62 240 47 230 34 224 45 216 39 184 70 179 55Z")+
  path("#356483","M0 64 31 52 58 60 82 76 167 75 203 58 230 52 260 44V155H0Z")+
  flurries(43,"#D7E8E5",2)+glint(63,15,4)+glint(156,21,8)+
  tree(47,141,.82)+tree(201,147,.80)+tree(235,151,1.15)+tree(9,148,1.2)+
  path("#B7D5DD","M-5 131Q55 121 152 134T264 122v64H-5Z")+
  path("#C4DBDD","M87 49C86 39 75 38 80 30S77 19 68 13Q87 16 85 25T94 41Z")+
  rect(78,36,18,39,1,"#984236")+rect(74,32,26,8,4,snow)+
  path("#4C3030","M49 84 133 34 202 89 202 153 48 153Z")+
  path("#A95232","M56 85H194V151H56Z")+
  repeat(6,i=>line("#823A27",2,`M57 ${94+i*10}H193`))+
  path("#2C3840","M28 94 64 45 107 48 130 28 177 48 194 48 223 92Z")+
  path("#FFF6D8","M25 88Q23 81 37 73L57 46Q62 40 79 42H192Q201 43 205 54L223 81Q233 99 215 94Q191 91 166 95L78 90Q26 101 25 88Z")+
  path("#A9CDDA","M28 91Q48 90 64 82L124 48 181 82 224 92Q219 99 209 95L176 97 56 95Q28 102 28 91Z")+
  path("#6A3528","M53 90 127 28 198 90Z")+path("#AE5931","M75 86 127 41 178 86Z")+
  line("#502B24",6,"M62 91H197M87 81V63M166 81V66")+
  line("#693F30",13,"M48 93 127 29 208 93")+
  line("#C6DCDA",14,"M47 86 127 23 208 86")+
  line(snow,10,"M46 83 126 21 151 41 162 48 208 84")+
  puff(127,61,32,"Heat")+dot(127,60,17,"#56302A")+dot(127,60,13,paint("Window"))+
  line("#8B492D",3,"M114 60H140M127 47V73")+
  [59,151].map(x=>group(`translate(${x} 104)`,puff(19,17,42,"Heat")+rect(-4,-4,45,43,2,"#572D24")+rect(0,0,37,34,1,paint("Window"))+
    path("#FFF8AF","M0 18 12 0H17L0 25Z M22 30 36 14V19L24 33Z")+line("#914523",3,"M18 0V34M0 16H37")+rect(-5,36,47,5,2,paper))).join("")+
  rect(106,100,40,55,1,"#482925")+rect(111,110,30,44,1,"#224348")+rect(116,113,20,20,2,paint("Window"))+dot(136,141,2.5,gold)+
  rect(49,88,155,21,2,"#612A22")+
  repeat(11,i=>path(i%2?paper:"#CB3528",`M${58+i*12.5} 83h12.7L${49+(i+1)*14.1} 101q-6 11-14.3 0Z`))+
  line("#FFF7DB",5,"M57 82H196")+line("#FFE2AA",2,"M69 87L67 94M96 87L95 94M126 87V94M156 87L157 94M183 87L185 94")+
  path("#D6E4E2","M0 145Q58 138 120 153Q200 145 261 147V179H0Z")+
  path(snow,"M-5 143Q27 132 63 145T130 157Q198 151 239 134L266 140V179H-5Z")+
  path("#DEB281","M115 153H138L158 174H87Z")+line("#8B6251",3,"M105 154H146M99 160H151")+line("#FEE4AA",2,"M105 152H146M99 158H151")+
  tree(19,193,.79,"#1B5A50","#133E3D",paper)+tree(248,189,.73,"#1B5A50","#133E3D",paper)+
  glint(41,57,7)+glint(222,104,5)+glint(144,132,3));

// Fir boughs: leaves follow a curved stem in alternating pairs.
const bough=(x,y,a,s=1)=>group(`translate(${x} ${y}) rotate(${a}) scale(${s})`,
  path("#16453F","M-4-15 Q49-11 89-40L81-22Q46 13-1 14Z")+line("#885429",4,"M0 0Q31-4 84-34")+
  repeat(8,i=>group(`translate(${i*10} ${-i*2-i*i*.26}) rotate(${-i*2})`,
    path(i%2?"#16614D":"#297058","M0 0Q5-27 17-33L8-9 23-22 9-2Q32-1 36 5L14 3 27 11Q6 8 0 0Z")+
    line(i%2?"#8DAA72":"#579774",2,"M2-3 13-25M7-2 26 2")))+
  path("#4B8E65","M74-27 109-49 94-33 116-34 78-24Z"));
const berries=(x,y)=>group(`translate(${x} ${y})`,
  [[1,0],[14,-5],[12,9]].map(([a,b])=>dot(a,b,7,"#8E251F")+dot(a-1,b-1,6,"#CE3F30")+dot(a-3,b-3,2,"#FFBD7C")).join(""));
const spade = group("translate(128 87) rotate(-48)",
  path("#482F21","M-9 -64H9V63H-9Z",shadow,3)+
  rect(-7,-59,14,127,3,"#BC622E")+rect(-5,-58,5,123,2,"#F6BD68")+
  path("#A74F23","M-22-86H22L20-63 8-48H-8L-20-63ZM-12-76 -10-66 0-56 10-66 12-76Z",shadow,3)+
  rect(-22,-87,44,9,4,"#F6BF63")+line("#FFE6AC",3,"M-18-85H17")+
  rect(-10,29,20,28,2,"#8FA8AA")+dot(0,36,3,paper)+
  path("#A8C4C9","M-32 47H32L28 80Q27 90 0 93Q-27 90-28 80Z",shadow,4)+
  path("#D9E6DC","M-29 49H-2L-8 85Q-22 84-24 79Z")+
  path("#51768B","M6 49H29L24 79 12 84Z")+
  line(paper,4,"M-27 49H26M-25 80Q0 91 25 80")+
  line("#587D88",5,"M0 44V69"));
const wrench = group("translate(128 87) rotate(48)",
  path("#895023","M-20-87Q-48-69-16-36L-14 53C-46 91 45 104 15 53L16-35Q49-65 20-87L18-63 0-53-18-63Z",shadow,5)+
  path(paint("Brass"),"M-18-87Q-48-66-12-38L-12 53C-45 88 45 99 12 53L12-38Q48-66 18-87V-64L0-54-18-64Z")+
  line("#FFF4BA",4,"M-18-85Q-42-65-10-39V51M18-83V-62L0-52")+
  line("#995128",10,"M0-28V46")+line("#CD8032",5,"M1-26V45")+
  dot(0,68,12,"#FFF2BA")+dot(0,67,10,shadow)+dot(0,69,8,pine));
const upgrades = scene("Upgrades",
  gradient("Forest","4C8469 1E574D 0E393B",true)+gradient("Brass","F8D37C D38C3E FFE395"),
  rect(0,0,256,174,0,paint("Forest"))+
  repeat(26,i=>group(`translate(128 86) rotate(${i*360/26})`,path("#EEE192","M-1 -43 -3 -128 4 -128 0 -43Z").replace("<path",'<path opacity=".13"')))+
  tree(2,166,1.33,"#245952","#103938","#366C60")+tree(250,165,1.28,"#285E54","#164549","#386E64")+
  flurries(57,"#7AA693",8)+
  line("#EFC274",1.6,"M115 16A73 73 0 1 0 141 16")+
  path("#FFDC87","M128 6 132 16 143 17 134 24 137 35 128 29 119 35 122 24 113 17 124 16Z")+
  glint(28,70,9,gold)+glint(223,78,7,gold)+glint(129,138,10,paper)+
  spade+wrench+glint(182,39,7,snow)+glint(163,128,6,snow)+
  bough(-16,180,10,.94)+bough(274,184,209,.88)+berries(23,146)+berries(221,149));

// The brightest pool of light is behind the lamp's glass.
const lantern = group("translate(126 91) rotate(-8)",
  line(shadow,7,"M-18 -49C-32 -92 32-92 18-49")+
  line("#F5C57B",3,"M-18 -49C-32 -92 32-92 18-49")+
  path("#8C331C","M-45-23H45L34 56H-34Z",shadow,5)+
  path(paint("Lamp"),"M-40-20H40L28 52H-28Z")+
  path("#F08919","M-12 45C-26 24-4 23 1-7Q28 33 10 45Z")+
  path(snow,"M-6 45Q-16 36 2 16Q13 37 6 45Z")+
  line("#7C341D",8,"M-28-21 -21 52M28-21 21 52")+
  line(gold,2.5,"M-31-21 -24 52M25-21 18 52")+
  path("#8A3D20","M-18-53H18L49-25H-49Z",shadow,4)+
  path("#DF852B","M-10-52H10L26-25H-26Z")+
  path("#FAD48A","M-15-52H-8L-22-25H-32Z")+
  rect(-54,-30,108,11,5,shadow)+rect(-51,-29,102,5,2,gold)+
  path(shadow,"M-38 45H38L48 65Q49 72 42 72H-42Q-49 72-48 65Z")+
  path("#CA6C21","M-35 49H35L43 64H-43Z")+
  path(gold,"M-18 49H12L18 64H-25Z")+
  line("#FFE8AC",3,"M-36 51H35")+
  glint(-35,-26,7,snow));
const bow = group("translate(111 37) rotate(-16)",
  path("#9A261F","M0 0Q-19 52-75 46L-59 34-72 19Q-37 37 0 0M0 0Q36 22 65-5L61 12 77 19Q31 39 0 0Z",shadow,2)+
  path("#D9402E","M0 0Q-39-33-52-16Q-58-3-47 15Q-36 27 0 0Q41 32 48 12Q58-15 44-19Q32-24 0 0Z","#70281F",3)+
  path("#91221C","M-3 1Q-55-12-45 9Q-40 21-3 1M3 0Q43-15 44 5Q38 18 3 0Z")+
  line("#DF442E",5,"M-55 41Q-29 37-12 14M24 9Q47 13 56 7")+line("#FA8058",4,"M-46-11Q-39-20-18-6M15-4Q35-19 42-13")+
  rect(-11,-11,22,25,8,"#A8261E")+rect(-9,-10,17,18,7,"#EB4932")+line("#FF936B",3,"M-5-6H1"));
const daily=scene("Daily",
  gradient("Night","112940 164769 6294A1")+
  gradient("Lamp","FFFEDA FFE569 FFA21B",true)+gradient("Glow","FFCA6ADD FFBB3E8C FFA43600",true),
  rect(0,0,256,174,0,paint("Night"))+
  flurries(77,"#D1E4D9",4)+
  tree(242,144,.97,"#195068","#1F4A5D","#779EAD")+tree(38,146,.72,"#225E71","#1B5868","#8CBAC1")+
  path("#AAD0D4","M-2 137Q26 114 122 150Q216 129 258 121V175H-3Z")+
  puff(127,98,114,"Glow")+glint(199,41,15,gold)+glint(30,49,8,paper)+glint(222,77,5,gold)+glint(51,88,12,paper)+
  lantern+bow+
  path("#E5F4E4","M-1 159Q21 134 86 151T167 156Q231 139 260 137V179H-1Z")+
  bough(3,184,-39,.93)+bough(-8,174,12,1.06)+bough(255,183,226,.92)+bough(272,182,263,.87)+
  berries(55,149)+berries(203,150)+glint(73,141,5)+glint(176,76,6));

const flake = (x,y,r,color) => group(`translate(${x} ${y}) scale(${r/22})`,
  repeat(6,i=>group(`rotate(${i*60})`,line(color,3.6,"M0 0V-21M-5-17 0-12 5-17"))));
function mitten(x,y,angle,flip,shade,mid,bright) {
  const shape="M-30-42H31V-12Q45-32 54-20Q65-8 47 17L31 37Q26 62 0 62Q-33 61-34 31Z";
  return group(`translate(${x} ${y}) rotate(${angle}) scale(${flip} 1)`,
    path(shade,shape,shadow,3)+
    path(mid,"M-28-40H28L26-1Q46-29 52-17Q56-4 41 13L27 27Q11 62-14 51Q-37 41-28-40Z")+
    path(bright,"M-27-26H-19L-23 31Q-23 43-12 51Q-29 46-30 26Z")+
    line(bright,3,"M35-8Q49-24 50-13")+
    line(shade,3,"M23 12q-2-11 6-20")+
    line(gold,4,"M-28-17H25M-28 37H24")+
    line(paper,3,"M-28 33l6-5 6 5 6-5 6 5 6-5 6 5 6-5 5 5")+
    flake(-2,5,20,paper)+
    rect(-38,-57,75,31,10,"#8E9F9D")+rect(-38,-60,75,30,10,snow)+
    repeat(6,i=>line("#E4D5AC",3,`M${-29+11.4*i} -49v14`))+
    path("#FFF8DA","M-38-50Q-45-65-27-62Q-16-69-6-61Q8-69 17-62Q36-67 37-52Z"));
}
const cord="M62 52C53 9 81 7 108 24S150 47 148 24C146 4 112 8 118 27S199 2 185 59";
const invite=scene("Invite",
  gradient("Frost","449A9B 8CC5C0 D2E5D4"),
  rect(0,0,256,174,0,paint("Frost"))+
  flake(17,20,18,"#B0D8C8")+flake(244,57,24,"#B7DCCF")+flake(132,126,40,"#DEF1DC")+
  flurries(64,"#DBEBD6",11)+
  line(pine,7,cord)+line(paper,4,cord)+
  mitten(76,96,-16,-1,"#8B2424","#C63E31","#EA6643")+
  mitten(175,95,17,1,"#0C3B44","#16585A","#398783")+
  glint(8,70,7)+glint(124,70,11)+glint(222,16,7)+glint(49,145,8)+glint(226,124,7)+
  bough(-7,174,12,.76)+bough(261,171,209,.7)+berries(15,157)+berries(226,160));
module.exports = [shop, upgrades, daily, invite];
