// Winter finds and workshop symbols. Keep live names and numbers out of the print.
// node assets/ui/keepsakes.cjs <output directory>
const fs=require("node:fs"), path=require("node:path"), sharp=require("sharp");
const ink="#193d40", bark="#592f25", paper="#fff4d4", gold="#f6b643", teal="#18827b", pine="#1b5b50";
const sky="#86c4d3", red="#cb3929", wine="#822322", cream="#fffceb", blue="#225879";
const p=(d,f,s=ink,w=5)=>`<path d="${d}" fill="${f}" stroke="${s}" stroke-width="${w}"/>`;
const l=(d,s=ink,w=5)=>p(d,"none",s,w);
const c=(x,y,r,f,s=ink,w=5)=>`<circle cx="${x}" cy="${y}" r="${r}" fill="${f}" stroke="${s}" stroke-width="${w}"/>`;
const box=(x,y,w,h,r,f,s=ink,t=5)=>`<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${f}" stroke="${s}" stroke-width="${t}"/>`;
const many=(n,fn)=>Array.from({length:n},(_,i)=>fn(i)).join('');
const g=(t,inner)=>`<g transform="${t}">${inner}</g>`;
const at=(x,y,a,k,inner)=>g(`translate(${x} ${y}) rotate(${a}) scale(${k})`,inner);
const rot=(a,inner)=>g(`rotate(${a} 100 100)`,inner);
const grad=(id,...colors)=>`<linearGradient id="${id}" x2=".35" y2="1">`+colors.map((v,i)=>`<stop offset="${i/(colors.length-1)}" stop-color="${v}"/>`).join("")+"</linearGradient>";
const G="url(#brass)",R="url(#cranberry)",T="url(#teal)",F="url(#snow)",B="url(#oak)";
const defs=`<defs>${grad("brass","#fff2a7","#ffd057","#d37a24")}${grad("cranberry","#ff7b4e",red,"#982427")}${grad("teal","#3e9990","#196263","#183c52")}${grad("snow","#fffcec","#fdf4da","#98d1d7")}${grad("oak","#fac27d","#c27846","#87462f")}</defs>`;
const shine=(x,y,k=1)=>at(x,y,0,k,p("M0 -15Q1 -1 13 0Q1 1 0 15Q-2 1 -13 0Q-1 -1 0 -15",paper,bark,1.7));
const snow=(x,y,k=1,color=paper)=>at(x,y,0,k,many(6,i=>g("rotate("+i*60+")",l("M0 0V-36M-10 -29L0 -19L10 -29",color,6))));
const knit=(x,y,color)=>at(x,y,0,1,many(6,i=>at(13*i,0,0,1,l("M0 0L6 6L12 0",color,3))));
const mitten=rot(-19,
 p("M61 146L51 104L27 85C10 63 40 47 58 69L61 45Q70 4 117 16Q152 21 152 76Q153 113 139 143Z",R,ink,6)+
 l("M78 48Q84 28 105 28M37 72L47 81","#ffb089",6)+snow(105,82,.93)+knit(63,122,paper)+
 box(50,138,99,36,10,F,ink,6)+many(6,i=>l("M"+(65+i*14)+" 146v19","#c39966",3)))+shine(157,40,.76);
function key(f){
 return c(0,0,30,f,bark,6)+c(0,0,15,paper,bark,4)+
 p("M-9 26H9V88H30V110H9V120H-9Z",f,bark,6)+l("M-2 34V105",cream,3)+l("M-14 49H14",bark,6);
}
const keys=at(113,54,-21,.98,key(F))+at(94,47,31,1.11,key(G))+
 l("M88 37C90 2 141 5 145 28Q149 43 131 57",bark,9)+l("M88 37C90 2 141 5 145 28Q149 43 131 57",gold,4)+
 at(128,43,30,.86,box(0,-20,54,38,10,R,bark,4)+c(12,0,4,cream,bark,3)+snow(34,0,.33))+shine(46,29);
const bear=c(100,130,48,B,bark,6)+[0,1].map(i=>g(i?"translate(200) scale(-1 1)":"",
 c(51,47,25,B,bark,6)+c(51,47,13,"#995036",bark,3)+
 c(43,118,23,B,bark,6)+c(58,160,27,B,bark,6)+c(58,163,15,paper,bark,3))).join("")+
 p("M82 98L132 104L147 156L122 152L114 116L73 114Z",R,bark,5)+
 c(100,68,53,B,bark,6)+c(100,86,25,"#ffdb9e",bark,3)+
 c(76,66,6,ink,ink,2)+c(124,66,6,ink,ink,2)+p("M89 77Q100 70 111 77L100 86Z",ink,ink,3)+
 l("M100 81V91M91 92Q100 98 109 92",bark,3)+l("M59 109Q101 133 139 109",bark,17)+l("M59 109Q101 133 139 109",red,10)+
 l("M117 127L133 122M109 39L113 32M118 44L122 37",paper,3);
const stripes=(x,y,a,fill)=>at(x,y,a,1,
 box(0,0,51,119,6,fill,ink,6)+l("M4 78H47M4 96H47",gold,7)+l("M4 86H47",cream,4)+
 many(5,i=>l("M"+(6+i*10)+" 118v12",ink,5))+snow(26,47,.5));
const scarf=stripes(107,56,18,T)+stripes(77,48,-27,R)+
 p("M25 55Q48 13 121 24Q174 24 170 66Q170 104 53 97Q17 95 25 55Z",R,ink,7)+
 l("M37 66Q107 74 157 41","#982427",6)+l("M41 48Q71 29 113 36","#ffa279",6)+
 l("M59 69L70 94M75 67L86 93",paper,6);
const hat=p("M34 133Q33 29 112 35Q160 39 174 130",T,ink,7)+c(111,34,23,R)+
 l("M53 101Q105 89 157 101M46 112H162",gold,5)+snow(103,78,.59)+snow(61,88,.31)+snow(148,88,.31)+
 box(22,118,162,49,16,R,ink,7)+many(9,i=>l("M"+(39+16*i)+" 129v27","#7e301f",4))+
 box(86,122,37,36,6,G,bark,3)+p("M91 149L105 129L118 149Z",pine,pine,2);
const lens=box(0,0,70,65,26,G,ink,6)+box(7,7,56,51,20,T,bark,3)+l("M15 34L34 16M24 42L47 16",sky,6);
const glasses=rot(-9,l("M16 102L25 58Q29 41 54 52M182 102L177 57Q172 40 148 52",ink,12)+
 l("M76 99Q101 78 123 101",bark,17)+l("M76 99Q101 78 123 101",gold,8)+at(13,78,0,1,lens)+at(117,78,0,1,lens))+shine(139,39,1.2);
const clockface=(color,marks=12)=>c(100,100,66,color,ink,6)+c(100,100,55,F,bark,4)+
 many(marks,i=>rot(i*360/marks,l("M100 53V60",bark,i%3?3:6)))+
 l("M76 80L100 100L129 74",ink,7)+l("M99 98L106 141",red,3)+c(100,100,6,gold,bark,3);
const alarm=l("M60 150L49 180M140 150L151 180M100 23V51",ink,12)+
 box(87,14,26,14,5,G)+p("M25 71Q0 27 61 16L79 36Z",R)+p("M175 71Q200 27 139 16L121 36Z",R)+
 at(0,10,0,1,clockface(R))+shine(172,91,.7);
const trumpet=rot(-21,l("M50 90H29M112 90H71Q39 90 39 119Q39 139 61 139H109Q125 139 125 122T94 106H45",bark,21)+
 l("M50 90H29M112 90H71Q39 90 39 119Q39 139 61 139H109Q125 139 125 122T94 106H45",gold,11)+
 p("M104 82Q140 78 162 45L162 128Q143 98 104 96Z",G,bark,6)+box(157,40,19,94,9,G,bark,5)+
 box(14,74,14,29,4,G,bark,4)+many(3,i=>at(60+i*17,57,0,1,box(0,0,11,66,3,G,bark,4)+box(-2,-4,15,8,3,cream,bark,3))))+shine(162,126);
const snowman=l("M65 132L25 94M30 99L39 80M139 139L177 105M169 114L181 117",bark,7)+
 c(100,139,47,F)+c(100,81,37,F)+c(100,138,4,ink)+c(100,158,4,ink)+
 c(84,76,3,ink)+c(107,76,3,ink)+p("M96 83L52 89L95 96Z","#f38929",bark,3)+
 box(62,106,81,18,8,R)+p("M106 110L124 106L140 141L119 148Z",R)+
 rot(7,box(66,20,67,40,6,T)+box(65,39,68,13,2,red,bark,3)+box(49,51,99,14,6,T));

const melter=box(48,45,112,129,25,R,ink,7)+
 box(40,77,128,12,4,T)+box(39,124,130,15,4,T)+box(39,139,130,45,6,B)+
 box(52,150,59,24,4,ink,bark,3)+many(5,i=>l("M"+(60+i*11)+" 155v13",gold,3))+
 box(73,91,61,23,6,T,bark,3)+c(144,98,16,G,bark,4)+l("M144 98L153 93",bark,4)+
 p("M61 59L18 28H181L150 59Z",F,ink,6)+l("M49 32L71 58M159 32L144 57",blue,4)+
 p("M19 32Q9 13 54 18C78 0 94 24 111 15Q137 11 161 21Q188 14 186 34Q171 38 160 32Q138 38 126 30Q101 25 95 38T75 31Q58 38 37 30Z",F,ink,5)+
 l("M47 132H31Q19 132 19 149V170",ink,16)+l("M47 132H31Q19 132 19 149V170",red,7)+shine(164,62,.85);
const snowflake=at(100,100,0,1,many(6,i=>g("rotate("+i*60+")",
  l("M0 0V-78M-22 -70L0 -47L22 -70M-15 -37L0 -21L15 -37",ink,22)))+
  many(6,i=>g("rotate("+i*60+")",l("M0 0V-78M-22 -70L0 -47L22 -70M-15 -37L0 -21L15 -37",sky,12)+
  l("M0 0V-78M-22 -70L0 -47L22 -70",cream,5)))+c(0,0,17,G,ink,5));
const letter=rot(-12,box(22,52,155,107,9,F,ink,7)+p("M26 153L94 91L173 153Z",paper,bark,4)+
 p("M23 58H175L113 119Q100 130 86 119Z",G,bark,4)+c(100,115,22,R,bark,5)+snow(100,115,.4))+
 c(151,51,35,T,ink,6)+l("M151 35V67M135 51H167",paper,10);
const watch=rot(-13,box(92,21,16,33,5,B)+box(73,12,54,17,4,G,bark,4)+
 p("M136 52L159 29L174 45L152 66Z",G)+at(-13,2,0,1.13,clockface(G)))+shine(159,108);
const map=rot(6,p("M15 45L72 25L122 47L182 20V152L126 174L71 153L17 179Z",F,ink,7)+
 p("M72 31L119 50L122 166L72 147Z","#d5ae69","none",0)+
 p("M21 144L21 54L65 36L66 127Z","#99b99c","none",0)+
 p("M30 99L51 49L70 98Z",pine)+p("M35 82L50 52L59 73L52 69L48 79Z",cream,"none",0)+
 `<path d="M36 132C45 105 113 182 134 91" fill="none" stroke="${wine}" stroke-width="7" stroke-dasharray="7 12"/>`+
 p("M140 111C140 111 105 74 105 53A35 35 0 1 1 175 53Q175 76 140 111Z",R,ink,6)+c(140,53,13,cream,bark,4));
const spanner=rot(-8,
 p("M47 131L109 69Q96 20 147 15L139 42L158 54L184 34Q190 81 134 91L79 154Q82 180 54 183Q22 187 16 159Q14 132 47 131Z",G,ink,7)+
 c(48,155,11,paper,bark,4)+l("M71 128L118 83",cream,6))+
 rot(15,l("M140 159L42 68",ink,25)+l("M140 159L42 68","#bd7542",13)+
 p("M17 91L14 59L58 25Q77 10 110 36L81 42L50 75L42 100Z",T,ink,6)+
 l("M23 62L62 34",sky,5)+l("M104 127L145 165",ink,34)+l("M104 127L145 165",red,22))+shine(159,112);
const grip=rot(-36,box(76,17,45,166,15,T,ink,7)+box(82,14,33,39,7,G,bark,5)+
 box(79,143,39,41,8,R,ink,6)+many(4,i=>at(76,67+17*i,0,1,l("M9 0H37",sky,6))))+
 at(129,86,24,.67,at(-97,-104,0,1,mitten))+shine(141,44);
const speed=at(103,110,0,1,
 p("M-70 43A83 83 0 1 1 70 43Z",T,ink,7)+
 l("M-62 23A66 66 0 0 1 23 -62",cream,8)+l("M33 -57A65 65 0 0 1 63 23","#ff9457",9)+
 many(8,i=>g("rotate("+(-104+i*30)+")",l("M0 -54V-44",paper,4)))+
 p("M-10 7L49 -43L9 24Z",G,bark,3)+c(0,12,14,R,bark,4)+box(-31,37,62,19,6,G,bark,5));
const aim=c(93,110,77,T,ink,6)+c(93,110,59,F,bark,4)+c(93,110,42,R,bark,4)+c(93,110,25,paper,bark,4)+c(93,110,12,R,bark,4)+
 l("M93 110L161 42",ink,14)+l("M93 110L161 42",gold,7)+
 p("M137 66L135 43L166 13L169 38L190 38L159 68Z",G,ink,5);
const spread=p("M16 95L64 50V75H136V50L186 95L136 139V115H64V139Z",G,ink,7)+
 l("M19 144V165H181V144",ink,9)+many(7,i=>l("M"+(40+i*20)+" 152v12",ink,4))+snow(100,39,.58,blue);
const gear=at(100,100,0,1,many(8,i=>g("rotate("+45*i+")",box(-15,-87,30,50,4,G,bark,6)))+
 c(0,0,68,G,bark,6)+c(0,0,48,T,bark,5)+snow(0,0,.94));
const art=[mitten,keys,bear,scarf,hat,glasses,alarm,trumpet,snowman,melter,snowflake,letter,watch,map,spanner,grip,speed,aim,spread,gear];

async function paint(out) {
  fs.mkdirSync(out,{recursive:true});
  const width=816,height=1020;
  const body=art.map((item,i)=>at(i%4*204+6,Math.floor(i/4)*204+6,0,.96,item)).join("");
  const sheet=`<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" stroke-linejoin="round" stroke-linecap="round">${defs}${body}</svg>`;
  const pixels=await sharp(Buffer.from(sheet),{density:216}).resize(width).ensureAlpha().raw().toBuffer();
  let seed=34;
  for(let i=0;i<pixels.length;i+=4){
    seed=(Math.imul(seed,1664525)+1013904223)>>>0;
    const ink=((seed>>>24)-127)/15;
    if(pixels[i+3]) for(let k=i;k<i+3;k++)pixels[k]=Math.min(255,Math.max(0,pixels[k]+ink));
  }
  const atlas=sharp(pixels,{raw:{width,height,channels:4}});
  await atlas.clone().png().toFile(path.join(out,"Keepsakes.png"));
  await atlas.resize(224).flatten({background:"#f8edcc"}).png().toFile(path.join(out,"proof.png"));
}
paint(process.argv[2]).catch(e=>{console.error(e);process.exitCode=1});
