// Winter post. Header (1024 x 160) and a seamless walnut ground (512 x 192).
// All lettering is supplied at runtime. The ridge and the bottom sill share a centre at x=512.
const ink = "#143F42", pine = "#19594F", leaf = "#2A7758", honey = "#EFC274";
const white = "#FFFBE4", cream = "#FFF1C7", red = "#C63E31", wine = "#862728";
const oak = "#532B23", dark = "#321B1A", bark = "#8E4728";
const repeat = (n,fn) => Array.from({length:n},(_,i)=>fn(i)).join("");
const group = (t,art) => `<g transform="${t}">${art}</g>`;
const at = (x,y,a,s,art) => group(`translate(${x} ${y}) rotate(${a}) scale(${s})`,art);
const p = (d,f,s="none",w=0) => `<path d="${d}" fill="${f}" stroke="${s}" stroke-width="${w}"/>`;
const l = (d,s,w) => p(d,"none",s,w);
const dot = (x,y,r,f,s="none",width=0) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${f}" stroke="${s}" stroke-width="${width}"/>`;
const fade = (alpha,art) => `<g opacity="${alpha}">${art}</g>`;
const fill = name => "url(#cm"+name+")";
function gradient(name,steps){
  return `<linearGradient id="cm${name}" x2="0" y2="1">${steps.split(" ").map((color,i,arr)=>
    `<stop offset="${i/(arr.length-1)}" stop-color="#${color}"/>`).join("")}</linearGradient>`;
}
const nail = (x,y,s=1)=>at(x,y,0,s,
  dot(0,1,7,dark)+dot(0,0,5.6,fill("Brass"),oak,1.5)+l("M-2.5 2.5 2.5-2.5",oak,1.8)+dot(-2.4,-2.4,1.4,cream));
const flash = (x,y,s)=>at(x,y,0,s,p("M0-12Q1-2 10 0Q1 1 0 12Q-2 1-10 0Q-2-2 0-12Z",white));
function sprig(x,y,a,s,shade){
  return at(x,y,a,s,
    p("M0 1Q34-26 88-4Q47 12 0 1Z",ink)+
    l("M-6 6Q40-9 93-5",oak,4)+
    repeat(10,i=>at(i*8,4-1.9*i+.12*i*i,-10+i*1.4,1-.045*i,
      p("M0 2Q1-9 10-18L7-9 19-19 13-7 25-13 12-1 23 4 12 5 22 14 7 8Z",
        i%2?shade:pine,ink,1.5)+l("M5-1 16-14M8 4 16 10",i%2?"#A4B76B":"#59976A",1.6)))+
    p("M74-6 89-13 87-8 108-9 88-3 95 2 75-2Z",shade,ink,1.7));
}
function holly(x,y,a,s){
  return at(x,y,a,s,
    p("M0 0Q9-5 7-16Q19-12 23-21Q29-11 43-17Q38-7 58 0Q40 4 44 15Q31 11 24 19Q18 10 6 15Q10 5 0 0Z",leaf,ink,3)+
    p("M3 0H54Q36 4 42 14Q32 10 25 17Q17 8 9 13Q11 7 3 0Z",pine)+
    l("M5 0 44-1M16-1 21-10M25-1 31 9","#9EBD76",2.5));
}
const berry = (x,y,s=1)=>at(x,y,0,s,dot(0,2,11,wine,dark,2.6)+dot(0,-1,9,red)+dot(-3,-4,3.2,"#FFAE73")+dot(-4,-5,1.3,white));
const cluster = (x,y,s)=>at(x,y,0,s,berry(4,-9)+berry(-10,4)+berry(11,8));
// Seeded grain. Seamless rings straddle a knot above and below its horizontal axis.
function grain(seed,width,y,h,kx,ky,spread,count){
  let state=seed;
  const next=()=>((state=(Math.imul(1664525,state)+1013904223)>>>0)/4294967296);
  const n=v=>Math.round(v*10)/10;
  const tau=2*Math.PI;
  const tone=["#1B0E0D","#ECA466","#2D1815","#D47B43"];
  function bend(x,base){
    const t=tau*x/width;
    const phase=seed*.43;
    const wave= Math.sin(t*3+phase+base*.046)+.5*Math.sin(t*8-phase)+.28*Math.sin(t*15+phase);
    const d=base-ky;
    const distance=Math.min(Math.abs(x-kx),width-Math.abs(x-kx));
    const growth=Math.exp(-Math.pow(distance/spread,2)-Math.abs(d)/9);
    return n(y+base+(wave+7*Math.sign(d)*growth)*Math.min(1,base/5,(h-base)/6));
  }
  const lines=repeat(count,i=>{
    const base=3+(h-6)*(i+next()*.7)/count;
    let d="M0 "+bend(0,base);
    for(let x=4;x<=width;x+=4)d+="L"+x+" "+bend(x,base);
    return fade(n(.07+next()*.11),l(d,tone[i%4],n(.6+next()*1.6)));
  });
  const scratches=repeat(count,i=>{
    const x=Math.floor(next()*(width-76))+4, b=4+next()*(h-8), len=12+next()*53;
    return fade(n(.08+next()*.13),l(`M${x} ${bend(x,b)}Q${n(x+len*.5)} ${bend(x+len*.5,b)} ${n(x+len)} ${bend(x+len,b)}`,tone[(i+seed)%4],n(next()+.6)));
  });
  return lines+scratches+at(kx,y+ky,0,spread/44,
    fade(.30,p("M-27 0Q-8-9 5-6Q19-5 29 0Q8 8-6 6Q-17 5-27 0Z","#68311E","#45241D",1.4)+
      p("M-16 0Q-3-6 14 0Q2 6-16 0Z","#351F19")+l("M-13 2Q0 8 16 1","#B06B46",1.2)));
}
const plankPaint=["8E5031 784027 733925 81462B 693920","7B442D 733A24 6A3523 763E25 60301E","8E4D2B 80452A 723B26 7D4025 6B3523"];
const wood=`<defs><clipPath id="cmTile"><rect width="512" height="192"/></clipPath>${plankPaint.map((c,i)=>gradient("Plank"+i,c)).join("")}</defs>`+
  '<g clip-path="url(#cmTile)">'+p("M0 0H512V192H0Z",dark)+
  repeat(3,i=>group("translate(0 "+i*64+")",
    p("M0 2H512V63H0Z",fill("Plank"+i))+
    grain(59+i*17,512,3,58,[118,365,194][i],[23,32,19][i],[38,28,45][i],18)+
    p("M0 1H512V4H0Z","#A5643F")+p("M0 60H512V63H0Z","#592C21")+
    fade(.5,l(`M${18+i*34} 2.5h89m60 0h${202-i*66}`,"#DB9258",1.4))))+
  "</g>";

// The sloped, built-up eaves have a blue shadow under the snow and a warm chamfer below.
const snowline="M8 89Q2 80 16 74Q27 56 67 63Q91 55 113 57Q140 45 173 49Q222 46 237 39Q247 35 266 38Q297 28 339 29Q388 16 435 18Q468 10 492 11Q509 2 534 9Q567 11 589 17Q634 13 668 25Q688 22 735 32Q777 34 793 42Q829 37 871 51Q901 50 921 56Q944 53 967 62Q990 58 1012 70Q1026 88 1012 93Q1001 98 988 92Q977 85 963 92Q948 104 940 88Q930 78 907 82Q887 88 874 79Q864 74 842 76Q808 90 798 69Q784 58 767 65Q742 69 706 56Q664 55 634 47L513 36Q422 45 388 50Q362 49 348 56Q329 63 290 58Q273 55 257 67Q250 75 229 69Q207 66 197 77Q185 88 171 76Q158 69 143 78Q125 86 93 84Q77 84 63 94Q51 105 39 94Q35 89 22 94Q11 97 8 89Z";
const frame =
  p("M24 150V89L512 23 1000 89V150Z",fill("Rafters"),dark,4)+
  repeat(20,i=>{const x=34+i*49,y=Math.round(102-Math.min(i,19-i)*6.5);
    return l(`M${x} ${y}V147`,oak,4)+l(`M${x+3} ${y}V147`,"#C77C45",2)})+
  p("M23 149V132H1001V149Z",fill("Sill"),dark,5)+
  l("M28 136H996","#E89C5A",2)+l("M25 148H999",oak,4)+
  p("M13 81 512 14 1011 81V113L512 49 13 113Z",fill("Sill"),dark,5)+
  l("M20 106 512 42 1004 106","#D88648",3)+
  l("M22 99 512 34 1002 99",oak,4)+
  p(snowline,"#96BFC4",ink,4)+
  p("M10 85Q9 74 36 68L92 61Q105 58 120 59Q142 49 182 52Q216 50 245 40L267 41 335 31 420 21Q456 19 503 10Q518 5 533 12L587 21 618 20Q648 21 678 29L733 35 808 45 872 54 947 60Q974 66 984 65Q1017 68 1016 84Q1008 93 988 85Q965 82 953 90Q945 91 939 83L926 77Q892 79 881 75Q862 68 829 70Q808 76 800 64Q791 54 761 58L723 53 644 42 514 27 432 37 345 49Q327 54 283 50Q254 60 238 63Q208 60 195 70Q186 78 176 70Q149 64 134 74Q100 82 77 78Q63 79 54 90Q40 89 31 84Q14 91 10 85Z",fill("Frost"))+
  l("M24 76Q54 63 88 65M121 63Q137 53 173 55M282 42 337 36M676 33 754 41M829 50Q843 47 866 56M917 63Q935 61 944 66M970 70Q993 66 1008 78",white,5)+
  l("M207 51 231 47M800 46 823 50M351 36 369 32M657 35 673 37",white,3)+
  nail(34,117,.84)+nail(990,117,.84)+nail(179,98,.8)+nail(845,98,.8);
function tip(){
  return sprig(141,113,216,1.02,leaf)+sprig(134,118,194,.93,"#2E654D")+
    sprig(137,117,-17,.89,leaf)+sprig(148,111,31,.76,"#397755")+
    holly(133,108,189,1.18)+holly(138,107,-41,.92)+holly(150,112,14,.92)+
    cluster(134,107,1.02)+
    l("M73 87Q87 92 91 87M163 75 183 68",white,3.5);
}
const panel = "M215 80Q227 80 227 68H797Q797 80 809 80V134Q797 134 797 146H227Q227 134 215 134Z";
const sign =
  p("M209 83Q222 82 222 68H802Q803 82 815 83V136Q803 136 802 150H222Q222 136 209 136Z",oak,dark,4)+
  p(panel,fill("Board"),dark,5)+
  '<g clip-path="url(#cmBoardClip)">'+fade(.22,group("translate(208 0)",grain(71,608,67,78,26,32,18,18)))+"</g>"+
  p(panel,"none",honey,3)+
  l("M222 86Q232 85 234 75H790Q792 85 802 86V128Q792 128 790 139H234Q232 129 222 128Z","#D89A54",1.6)+
  nail(235,107,.95)+nail(789,107,.95);
// A curled postal horn with a red silk binding, suspended in the pediment.
const postHorn = at(511,36,-7,1,
  l("M-64 8H-12Q21 10 20-9Q19-26-1-25Q-24-24-22-4Q-20 18-1 19Q15 20 23 9L37-3",dark,14)+
  l("M-64 8H-12Q21 10 20-9Q19-26-1-25Q-24-24-22-4Q-20 18-1 19Q15 20 23 9L37-3",honey,8)+
  l("M-63 6H-21M-18-15Q-8-29 11-19M-13 11Q2 22 16 12",white,2.7)+
  p("M14 9Q37-3 45-23L60 8Q36 3 21 17Z",fill("Brass"),dark,3.4)+
  l("M44-22 60 8",dark,9)+l("M44-22 60 8",honey,4)+l("M45-20 51-9",cream,2.5)+
  l("M-64 1V15",dark,9)+l("M-64 1V15",honey,5)+
  p("M-14 15Q-22 30-42 22L-37 14-44 11-20 6-43-5Q-28-19-13 1Q-1-11 4-4Q4 7-8 10L6 23Q-6 27-14 15Z",red,oak,3)+
  p("M-14 11Q-25 24-33 18L-29 11ZM-7 2-3-1-2 5-9 9Z",wine)+
  dot(-14,8,7,red,oak,2.5)+l("M-30-7Q-23-8-16 1M-17 6-13 5","#FF9163",2.7));
const roof = "<defs>"+
  gradient("Frost","FFFBE4 FFF3CA D5E5D5")+
  gradient("Rafters","693422 9B502D 753C27")+
  gradient("Sill","AE5A2D 7F432B 55291D")+
  gradient("Board","663725 472621 3B211F 522B20")+
  gradient("Brass","873D20 FFF1C7 EFC274 AD562D")+
  '<clipPath id="cmBoardClip">'+p(panel,oak)+"</clipPath></defs>"+
  '<g stroke-linejoin="round" stroke-linecap="round">'+frame+
  tip()+group("translate(1024 0) scale(-1 1)",tip())+
  sprig(474,52,199,.95,leaf)+group("translate(1024 0) scale(-1 1)",sprig(474,52,199,.95,leaf))+
  cluster(429,50,.63)+cluster(595,50,.63)+
  sign+postHorn+flash(449,28,.65)+flash(562,22,.6)+"</g>";

module.exports = [roof, wood];
