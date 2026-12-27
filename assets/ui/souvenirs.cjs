// Original artwork for the winter post. Local coordinates are in printer's cells of 256 square.
const ink = "#143F42", pine = "#19594F", honey = "#EFC274", cream = "#FFF1C7";
const red = "#C63E31", brown = "#532B23", wine = "#862728", white = "#FFFBE4";
const rust = "#AF5327", brass = "#8A4227", ice = "#B6DDE2", blue = "#22506A";
const style = (f,s,w) => `fill="${f}" stroke="${s}" stroke-width="${w}"`;
const p = (d,f,s="none",w=0) => `<path d="${d}" ${style(f,s,w)}/>`;
const l = (d,s,w) => p(d,"none",s,w);
const g = (t,art) => `<g transform="${t}">${art}</g>`;
const at = (x,y,a,k,art) => g(`translate(${x} ${y}) rotate(${a}) scale(${k})`,art);
const e = (x,y,rx,ry,f,s="none",w=0) => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" ${style(f,s,w)}/>`;
const c = (x,y,r,...paint) => e(x,y,r,r,...paint);
const r = (x,y,w,h,rx,f,s="none",sw=0) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${rx}" ${style(f,s,sw)}/>`;
const repeat = (n,fn) => Array.from({length:n},(_,i)=>fn(i)).join("");
const shine = (x,y,k,color=cream) => at(x,y,0,k,p("M0 -14Q2 -2 12 0Q2 1 0 14Q-2 1 -12 0Q-2-1 0-14Z",color,brown,1.2));
const flake = (x,y,k,color=cream) => at(x,y,0,k,repeat(6,i=>
  g("rotate("+i*60+")",l("M0 0V-21M-6-16 0-10 6-16",color,4))));
const stitch = (d,color,w=2) => `<path fill="none" stroke="${color}" stroke-width="${w}" stroke-dasharray="4 6" d="${d}"/>`;
const palettes={
  brass:"88401F F8B944 FFE18B D7812B 8F3D26", coin:"FFF199 F1AC33 D17926", copper:"A44926 FFB361 BC5926 853622",
  hide:"DF8541 A8522E 653728", leather:"C36A32 8E422D 522F2A", velvet:"E95B3F C63E31 852329",
  enamel:"8E2826 E9563A C63E31 761F24", pine:"438869 186559 123D40", steel:"ABCBD2 5B8191 204655",
  snow:"FFFBE4 FFF7DC B0D5D9", sky:"174363 398398 BBE2DF", jewel:"A9F4EB 33B3BB 166882",
  glass:"EFF8DA 93CED3 367A8D", light:"FFFCE3 FFD75B F58326", glow:"FFDE72FF FFAE4677 FFAB3000",
};
const fill = key => "url(#souvenir_"+key+")";
function vignette(index,art){
  const body=art.replaceAll("souvenir_","souvenir"+index+"_");
  const defs=Object.entries(palettes).map(([key,colors])=>{
    const id="souvenir"+index+"_"+key;
    if(!body.includes("#"+id+")"))return "";
    const tag=key==="glow"?"radialGradient":"linearGradient";
    const axis=tag==="radialGradient"?"":(["copper","brass","enamel"].includes(key)?'x2="1" y2="0"':'x2=".22" y2="1"');
    return `<${tag} id="${id}" ${axis}>${colors.split(" ").map((col,i,arr)=>
      `<stop offset="${i/(arr.length-1)}" stop-color="#${col.slice(0,6)}" stop-opacity="${col.length===8?parseInt(col.slice(6),16)/255:1}"/>`).join("")}</${tag}>`;
  }).join("");
  return `<defs>${defs}</defs><g stroke-linecap="round" stroke-linejoin="round">${body}</g>`;
}
const metallic = fill("brass"), frost=fill("snow"), fire=fill("light");
const berry = (x,y) => c(x,y,9,red,brown,2.5)+c(x-3,y-3,2.7,cream);
function sprig(x,y,a,k){
  return at(x,y,a,k,
    p("M-3-6Q36-9 85-35L81-20Q39 3-5 10Z",pine)+l("M0 0Q39-9 87-29",rust,4)+
    repeat(8,i=>at(i*10,-2*i-.21*i*i,-2*i,1,
      p("M0 0Q5-27 17-33L8-9 23-22 9-2Q32-1 36 5L14 3 27 11Q6 8 0 0Z",i%2?pine:"#367D59",ink,1.4)+
      l("M2-3 13-25M7-2 26 2",i%2?"#8DAA72":"#579774",2.4)))+
    p("M74-27 109-49 94-33 116-34 78-24Z","#4B8E65",pine,2));
}
function bow(x,y,a,k){
  return at(x,y,a,k,
    p("M0 0Q-19 52-75 46L-59 34-72 19Q-37 37 0 0M0 0Q36 22 65-5L61 12 77 19Q31 39 0 0Z",wine,brown,4)+
    l("M-55 41Q-29 37-12 14M24 9Q47 13 56 7","#E74A34",6)+
    p("M0 0Q-39-33-52-16Q-58-3-47 15Q-36 27 0 0Q41 32 48 12Q58-15 44-19Q32-24 0 0Z",fill("velvet"),brown,4)+
    p("M-3 1Q-55-12-45 9Q-40 21-3 1M3 0Q43-15 44 5Q38 18 3 0Z",wine)+
    l("M-46-11Q-39-20-18-6M15-4Q35-19 42-13","#FF9761",4)+
    r(-11,-11,22,25,8,wine,brown,3)+r(-9,-10,17,18,7,"#EB4932")+l("M-5-6H1","#FFA267",3));
}
function coin(x,y,k=1,a=0){
  return at(x,y,a,k,c(0,3,35,brass,brown,4)+c(0,0,34,fill("coin"),brown,3)+
    c(0,0,27,"none",rust,3)+l("M-30-4Q-25-29 1-30",white,3.5)+
    flake(0,2,.89,rust)+flake(0,0,.89,cream));
}
function rolls(x,y,k,n){
  return at(x,y,0,k,repeat(n,i=>g("translate(0 "+(-11*i)+")",
    r(-36,-7,72,14,6,metallic,brown,3)+l("M-29-3H21",honey,2)+repeat(6,j=>l(`M${j*10-24} -2v5`,brass,1.7))))+
    e(0,-11*(n-1)-3,33,5,honey,brass,2));
}
function crystal(x,y,k,a=0){
  return at(x,y,a,k,p("M0-50 31-22 27 25 0 52-27 26-32-17Z","#78C5E5",ink,5)+
    p("M0-48 12-19-13-15-30-18Z",white)+p("M0-48 12-19 29-21Z","#2B7BAC")+
    p("M-13-15 12-19 9 18-11 16Z","#58AFE2")+p("M-25 26-11 16 0 49Z","#22547A")+
    p("M-11 16 10 18 0 49Z","#2C799F")+p("M0 49 10 18 26 25Z","#184C76")+
    l("M-30-17-13-15 12-19 29-21M0-48 12-19 10 18 0 49-11 16-13-15 0-48M-11 16 10 18",white,1.8)+
    shine(-19,-19,1.2,white));
}

// 01. Accordion pocket with gussets, a stitched leather flap and fresh powder.
const pocket=
  g("rotate(-7 128 133)",
    r(37,27,183,139,30,fill("leather"),ink,8)+
    r(48,37,161,97,22,"#64342B",rust,4)+stitch("M54 92V64Q54 44 77 44H182Q202 44 202 63V94",honey)+
    r(108,13,42,55,8,fill("hide"),brown,5)+r(115,22,28,22,4,metallic,brown,4)+l("M129 31V42",brown,5)+
    p("M26 121Q14 110 32 94Q108 69 218 93Q233 99 229 121L216 198Q205 224 167 224H72Q40 224 31 190Z",fill("leather"),ink,8)+
    e(127,108,100,32,brown,"#D58B52",5)+
    p("M31 120Q27 80 68 80Q74 54 103 69Q132 36 156 66Q191 62 196 92Q224 83 225 125L190 158H44Z",frost,ink,5)+
    p("M40 119Q67 87 93 99Q109 82 124 92Q147 73 175 100Q203 93 216 119L205 139H49Z",ice)+
    l("M77 82Q90 68 105 78M113 94Q131 78 143 90",white,5)+
    p("M33 114Q127 144 217 114L205 197Q201 225 175 227H80Q43 227 41 198Z",fill("hide"),brown,6)+
    l("M44 123Q132 150 209 123","#F8AB63",4)+
    stitch("M49 137Q134 161 202 137L194 197Q192 213 169 214H81Q55 213 55 194Z",honey,3)+
    repeat(5,i=>l(`M${63+i*7} 196l7 8`,"#8A4027",2.7))+
    r(110,129,38,71,9,fill("leather"),brown,5)+r(104,147,49,36,6,metallic,brown,5)+
    r(114,155,29,19,3,brown)+c(128,164,6,cream)+
    l("M29 142 35 173M220 139 214 176",rust,4))+
  shine(44,47,1)+shine(219,79,.9);

// 02. Rolled shearling cuffs, leather quarters, brass hooks and toothed rubber soles.
function boot(x,y,k,a){
  return at(x,y,a,k,
    p("M-72-60H20L17 24Q39 39 68 43Q95 48 96 76L96 87H-74Q-81 76-72 42Z",fill("velvet"),ink,7)+
    p("M-69 12Q-48 45-8 43Q10 43 28 29Q34 35 56 40Q23 43 27 83H-71Z",wine)+
    p("M-68 41Q-23 40-21 77H-72Z",fill("leather"),brown,4)+
    p("M42 73Q44 48 62 45Q94 45 94 75Z",fill("hide"),brown,4)+
    p("M-74 71Q-18 79 89 70L98 74 97 90 80 99H-72Q-81 97-74 71Z",brown,ink,5)+
    l("M-69 77Q22 84 90 75",honey,4)+repeat(8,i=>r(-68+i*20,91,13,12,2,ink))+
    r(-22,-52,37,80,8,brass,brown,4)+
    repeat(3,i=>at(-3,-29+i*22,0,1,c(-18,0,6,honey,brown,3)+c(18,0,6,honey,brown,3)+l("M-17 0 18 0",cream,5)))+
    l("M-58-36V9","#FC8E56",5)+stitch("M-61 27Q-28 46-9 36",cream)+
    l("M57 58Q68 49 79 58",honey,3)+
    p("M-79-84Q-71-100-54-94Q-35-105-19-96Q3-105 18-94Q33-95 34-79L32-54Q22-39 7-45Q-9-37-23-45Q-39-34-53-43Q-69-37-81-52Z",frost,ink,6)+
    repeat(5,i=>l(`M${-69+i*21} -76l1 15`,"#E8D4AD",4)));
}
const boots=boot(89,100,.83,-11)+boot(154,144,.93,5)+shine(218,68,.92);

// 03. A mitten curls round the handle. The end caps are turned steel.
const weight = side=>g("scale("+side+" 1)",
  r(46,-39,28,78,8,fill("steel"),ink,6)+r(65,-53,32,106,11,fill("steel"),ink,6)+
  r(92,-37,16,74,6,blue,ink,5)+r(103,-13,12,26,5,metallic,ink,5)+
  l("M53-14V-26Q55-34 61-32M73-22V-38Q74-44 80-44H87M98-19V-29",ice,4)+
  l("M73 22V38Q74 44 80 44H87","#1A3E54",4));
const arms=
  g("translate(10 0) rotate(-16 128 122)",
    r(80,72,94,128,33,fill("pine"),ink,7)+
    g("translate(128 84)",r(-82,-13,164,26,6,metallic,ink,6)+l("M-70-6H68",cream,4)+weight(-1)+weight(1))+
    p("M77 185Q54 143 65 118Q70 103 84 111L85 81Q86 52 108 57H148Q174 56 174 86V177Z",fill("velvet"),ink,7)+
    p("M92 78Q94 62 109 64H148Q165 64 164 89Q157 111 134 108L103 102Z","#E65B3A")+
    repeat(4,i=>at(95+i*19,0,0,1,
      l("M0 65Q11 65 11 79V96",wine,3.4)+l("M-1 73V83","#FF9863",3)))+
    p("M75 145Q52 110 73 97Q100 80 133 100Q149 117 126 128L107 132",red,wine,5)+
    l("M69 116Q72 88 111 102","#FF9965",5)+
    flake(140,146,1.18)+stitch("M165 85V147",honey)+
    p("M84 207H174V233H84Z",fill("pine"),ink,6)+
    r(71,176,114,41,13,frost,ink,7)+repeat(7,i=>l(`M${84+i*14} 188v18`,"#D4B98A",4)))+
  shine(71,47,1.05)+shine(189,147,.7);

// 04. Glass preserves jar. The coins sit behind a bright caustic on the shoulder.
const tips=
  l("M69 74Q54 20 124 19Q193 15 182 77",ink,11)+l("M69 74Q54 20 124 19Q193 15 182 77",honey,5)+
  p("M69 63H188V82Q218 99 218 129V198Q216 233 185 233H71Q39 231 39 198V129Q39 98 69 81Z",fill("glass"),ink,8)+
  p("M52 132Q72 110 122 117Q196 119 205 138V201Q200 221 182 221H76Q54 215 51 199Z","#38696D")+
  coin(91,132,.97,-22)+coin(145,131,1.1,14)+rolls(165,204,.93,5)+rolls(90,204,.94,3)+coin(122,175,1.12,-12)+
  l("M61 129Q61 119 78 107M180 98Q195 98 202 112",ice,4)+
  l("M52 168V127Q52 105 74 94M77 222H155",white,7)+l("M205 132V192Q204 209 188 215",ice,4)+
  l("M62 158V187",ice,3)+
  r(57,51,143,33,10,metallic,ink,7)+repeat(10,i=>l(`M${69+i*13} 60v13`,brass,2.6))+
  bow(147,65,-8,.99)+shine(44,124,1.2,white)+shine(220,95,.75);

// 05. Brass pocket compass with a faceted ice needle.
const compass=at(128,139,-17,1,
  c(0,-105,18,"none",brown,13)+c(0,-105,18,"none",honey,6)+r(-12,-104,24,23,6,metallic,brown,4)+
  c(0,3,99,fill("copper"),ink,8)+c(0,-3,97,fill("coin"),brown,5)+
  c(0,-3,84,fill("pine"),brown,5)+c(0,-3,74,"none",honey,2)+
  repeat(24,i=>g("translate(0 -3) rotate("+i*15+")",l("M0-81V-75",cream,i%3?2:4)))+
  repeat(8,i=>g("translate(0 -3) rotate("+i*45+")",
    p("M-20 0 0-"+(i%2?60:71)+" 20 0Z",honey)+p("M0 0V-"+(i%2?60:71)+"L20 0Z",brass)))+
  c(0,-3,39,blue,cream,3)+crystal(0,-4,1.18,34)+
  l("M-90-4A89 89 0 0 1-25-89",white,5))+shine(220,92,1.2)+shine(54,203,.8);

// 06. Paper-wrapped parcel. The ribbon passes under the folded lid.
const gift=
  p("M36 87 167 70 219 96 211 214 161 237 40 211Z",fill("coin"),ink,8)+
  p("M161 110 219 91 211 214 161 237Z",fill("leather"),brown,4)+
  p("M37 100 161 118 218 93 216 126 161 148 38 130Z",brass)+
  p("M81 111 117 115 117 228 83 221Z",fill("velvet"),wine,4)+l("M88 134V216","#FF8B64",4)+
  p("M180 112 201 107 198 220 181 228Z",wine,brown,3)+
  p("M24 74 83 51 231 69 229 107 160 134 26 112Z",fill("coin"),ink,7)+
  p("M26 77 160 97 229 70 84 51Z",cream,brass,4)+
  p("M160 97 229 70 229 107 160 134Z",rust,brown,4)+
  p("M76 84 141 56 169 61 114 90 114 126 77 120Z",red,wine,4)+
  p("M45 65 71 56 210 77 208 115 183 124 185 84Z",red,wine,3)+
  l("M83 89 84 114M122 70 178 79","#FF835C",4)+
  sprig(107,64,205,.83)+sprig(135,68,0,.95)+
  bow(127,65,-7,1.38)+berry(188,54)+berry(202,65)+
  flake(58,163,.87)+flake(138,195,.76)+shine(39,114,1.1)+shine(222,162,.89);

// 07. The pearls at the tips sit in tiny gold settings.
function gem(x,y,k){
  return at(x,y,0,k,p("M0-28 21 0 0 28-21 0Z",cream,brown,4)+
    p("M0-20 14 0 0 19-14 0Z",fill("jewel"),ink,3)+p("M0-17 0 1-12 0Z",white));
}
const vip=g("translate(6 8) rotate(-7 128 129)",
  p("M37 111 73 52 118 112 181 49 219 104 203 161H43Z",fill("copper"),brown,7)+
  p("M25 63Q88 155 126 31Q167 153 232 66L203 190Q133 228 53 193Z",fill("coin"),ink,8)+
  p("M38 97Q65 140 100 114L126 61 143 109Q185 156 216 98L195 172H60Z",metallic)+
  l("M36 91Q95 158 126 50M202 111Q210 103 220 88",cream,5)+
  [[26,64],[73,52],[126,31],[181,49],[232,66]].map(([x,y])=>c(x,y,13,fill("coin"),brown,5)+c(x-2,y-2,7,white)).join("")+
  p("M49 172Q125 194 207 172L204 203Q132 229 51 204Z",metallic,ink,6)+
  l("M52 173Q128 194 205 173",cream,5)+l("M55 198Q121 219 200 198",honey,5)+
  gem(126,124,1.49)+gem(68,142,.78)+gem(183,142,.78)+
  repeat(7,i=>c(67+i*20,190+6*Math.sin(i*.52),5.6,i%2?cream:pine,brown,2)))+
  shine(88,56,.9)+shine(202,179,1.3);

// 08. Powder feeds through a short copper throat. An enamel arrow follows the payout.
const autoSell=
  p("M36 72Q28 44 56 43Q67 20 85 30Q105 3 134 30Q171 16 179 48Q198 51 195 80Z",frost,ink,6)+
  p("M47 72Q60 52 88 57Q109 30 131 52Q170 39 185 70Z",ice)+
  p("M27 70H203L139 138V162Q121 175 92 162V138Z",fill("copper"),ink,8)+
  p("M42 88H189L174 106H60Z",brass)+
  repeat(5,i=>l(`M${135+i*8} 104l-8 12`,brass,2.5))+
  l("M68 97 99 134V155",honey,6)+l("M92 136Q118 142 139 136",brown,5)+
  r(16,65,195,30,10,metallic,ink,7)+l("M29 74H131",white,4)+
  repeat(5,i=>c(37+i*38,82,3.6,brass))+
  p("M181 110Q236 116 225 173L241 175 201 207 174 159 193 165Q202 131 181 110Z","#43935E",ink,7)+
  l("M212 144Q219 153 211 178L219 179",cream,4)+
  rolls(69,226,.81,3)+coin(116,203,1.04,-12)+coin(161,214,.72,22)+shine(48,169,1.3)+shine(181,42,.82);

// 09. A vacuum flask and its webbing handle.
const boost=g("rotate(18 128 130)",
  p("M156 95Q215 77 218 119V165Q218 187 175 194L161 173 184 161V118L154 121Z",fill("pine"),ink,8)+
  l("M181 101Q205 94 207 118V159","#7BB996",5)+
  r(80,27,75,53,11,metallic,ink,7)+
  p("M81 64H154Q182 78 182 101V213Q180 233 161 233H75Q54 233 54 211V101Q54 77 81 64Z",fill("enamel"),ink,8)+
  r(68,30,100,40,12,fill("steel"),ink,6)+e(118,30,48,9,ice,ink,5)+
  l("M79 48V59",white,5)+repeat(8,i=>l(`M${91+i*9} 49v12`,blue,3))+
  r(54,94,128,13,4,metallic,brown,4)+r(54,202,128,18,6,metallic,brown,4)+
  repeat(5,i=>l(`M146 ${146+i*8}l17 -14`,wine,3))+
  l("M67 117V188","#FF946A",6)+
  p("M122 110H153L127 147H151L94 200 106 165H85Z",honey,brown,5)+
  p("M125 114H144L117 151H140L107 182 116 160H96Z",white))+
  shine(56,56,1.33,honey)+shine(218,95,1.18,honey)+shine(208,213,.84)+
  l("M23 84 39 94M65 23 72 40M213 60 201 72",rust,5);

// 10. A glass globe with curling drifts and a storm cloud eclipsing the mountains.
const blizzard=
  r(66,160,125,52,13,fill("leather"),ink,7)+
  c(128,105,91,fill("sky"),ink,8)+
  p("M62 155 111 99 143 145 164 115 198 153Q132 212 62 155Z","#507B8D")+
  p("M87 127 111 99 133 129 114 119 110 125 103 119Z",frost)+
  p("M63 104Q63 78 89 79C84 52 122 37 141 60Q165 53 173 76Q203 76 192 103Z",fill("steel"),blue,5)+
  l("M75 90Q82 82 97 87Q96 54 127 59",ice,5)+
  l("M69 110H147C186 110 161 70 144 94M57 126H119M137 127H175C193 127 198 141 183 148M85 143H131Q161 143 154 160Q149 170 136 158","#144E63",12)+
  l("M69 107H147C186 107 161 67 144 91M57 123H119M137 124H175C193 124 198 138 183 145M85 140H131Q161 140 154 157Q149 167 136 155","#A4EAF2",7)+
  l("M75 104H142M76 120H95M143 121H164",white,2.5)+
  p("M61 154Q79 141 120 165Q158 178 186 151Q199 145 195 158Q125 229 61 154Z",frost)+
  [[79,72],[93,148],[169,155],[130,84],[53,98],[176,67],[198,107],[153,42]].map(([x,y])=>c(x,y,3.4,white)).join("")+
  flake(121,74,.61,white)+l("M52 81Q67 36 111 28M182 46Q205 69 207 102",white,6)+
  p("M64 184H192L212 218Q216 233 198 234H59Q38 232 44 218Z",fill("leather"),ink,7)+
  r(54,182,148,17,7,metallic,ink,5)+l("M56 221H199",rust,6)+
  c(128,208,23,pine,brown,4)+flake(128,208,.78)+shine(60,64,1.03,white)+shine(209,132,.89);

// 11. Gold in a gathered buckskin bag.
const bag=
  p("M90 91 53 46Q52 29 79 27Q100 7 129 26Q171 13 185 42L149 92Q200 116 203 176Q207 218 159 226H75Q23 224 24 175Q25 127 90 91Z",fill("hide"),ink,8)+
  p("M92 79 74 35Q77 23 88 40L108 72 113 34Q125 16 132 33L123 76 152 39 142 84Z",honey)+
  p("M81 105Q61 114 48 148L88 123 85 158 116 108Z","#D67F3E")+
  p("M33 194Q64 212 106 209Q161 198 164 129Q183 144 178 163Q196 191 155 217L74 221Q40 216 33 194Z",brass)+
  l("M76 91Q123 75 160 90M83 80Q117 91 156 81M146 81Q174 57 186 74Q199 97 152 92Q187 102 179 131",brown,14)+
  l("M76 91Q123 75 160 90M83 80Q117 91 156 81M146 81Q174 57 186 74Q199 97 152 92Q187 102 179 131",honey,7)+
  repeat(5,i=>l(`M${121+i*7} 112l9 11`,brass,2.8))+
  stitch("M41 181Q44 147 69 132M46 201Q65 219 92 214",cream,3)+
  c(102,160,40,pine,brown,4)+c(102,160,34,"none",honey,2)+flake(102,160,1.2)+
  rolls(197,218,.98,4)+coin(159,204,1,-20)+shine(219,151,.88)+shine(43,99,.76);

// 12. A cedar trunk held open by its contents.
function chest(){
  return p("M37 132 28 63Q24 36 49 26L174 17Q198 18 200 44L207 115Z",fill("leather"),ink,8)+
    p("M49 102 44 61Q41 43 61 40L166 33Q184 32 185 54L189 104Z",brown,brass,5)+
    l("M48 72 185 61M49 96 186 85",brass,4)+
    p("M28 117 191 100 229 122 221 208 173 231 32 212Z",fill("hide"),ink,8)+
    p("M173 140 225 122 218 206 173 228Z",brass,brown,5)+
    rolls(73,125,1,4)+coin(110,93,1.08,-20)+rolls(158,125,1.09,4)+coin(183,103,.88,12)+
    p("M25 117 173 136 230 113 231 138 174 158 25 140Z",metallic,ink,6)+
    l("M37 125 166 142",cream,4)+
    l("M36 178 169 195 217 174",brown,5)+
    p("M43 141 61 144 62 215 43 213ZM142 154 161 157 159 226 141 224Z",metallic,brown,4)+
    l("M69 162 76 163M68 169 79 171M129 206 134 206M178 209 209 192",rust,2.5)+
    p("M84 139 124 145 122 178 102 189 83 175Z",fill("coin"),brown,5)+
    c(103,157,6,brown)+l("M103 160V173",brown,6)+
    [[50,152],[52,203],[152,166],[151,214]].map(([x,y])=>c(x,y,3,brown)).join("");
}
const cashM=chest()+shine(61,68,1.1)+shine(212,90,.82)+shine(133,201,.81);

// 13. A treasury spilling out of the same trunk, with a chain of pearls.
const cashL=
  at(34,14,-6,.75,chest())+
  rolls(203,191,.88,7)+rolls(58,207,1.11,5)+rolls(118,215,1.2,4)+
  coin(73,188,.96,16)+coin(209,206,.92,-11)+coin(119,211,.74,22)+
  crystal(151,167,1.12,29)+
  repeat(12,i=>c(146+7*i,205+22*Math.sin(i*.31),6.4,cream,brass,2))+
  shine(32,130,1.2)+shine(215,42,1.3)+shine(89,57,.89);

// 14. Two warm windows across a bank of new snow.
const fir = (x,y,k)=>at(x,y,0,k,
  p("M0-108-22-68-14-71-29-37-18-41-35-6 33-6 18-41 28-37 13-69 22-66Z",pine,ink,4)+
  p("M0-108-20-73-6-81 2-77 10-84 20-71ZM-10-68-25-43-7-53 2-46 11-54 25-42 10-66 1-61ZM-12-36-30-13-9-22 1-17 12-24 27-15 13-39 1-31Z",frost));
function house(x,y,k,facade){
  return at(x,y,0,k,
    r(22,-100,16,62,1,brass,brown,5)+r(18,-105,24,11,4,frost,ink,4)+
    p("M-55-55 0-103 55-55V0H-55Z",facade,ink,6)+
    l("M-49-60V-2M48-60V-2M-49-51H48M0-92V-53",brown,5)+
    l("M-67-49 0-110 66-49",ink,20)+l("M-67-50 0-111 66-50",rust,11)+
    l("M-67-56 0-117 66-56",ink,16)+l("M-67-56 0-117 66-56",frost,10)+
    c(0,-75,15,fire,brown,4)+l("M0-88V-62M-12-75H12",brass,3)+
    r(-10,-40,23,42,1,pine,brown,4)+c(5,-17,2,cream)+
    [-31,31].map(x=>at(x,-27,0,1,c(0,0,24,fill("glow"))+r(-11,-14,22,28,2,fire,brown,3)+
      l("M0-14V14M-11 0H11",brass,2.5)+r(-14,13,28,5,2,white))).join(""));
}
const village=
  fir(59,174,1.17)+fir(137,129,1.03)+fir(208,171,.92)+
  p("M24 171Q66 145 125 167Q201 135 231 166Q264 190 215 197Q141 226 60 213Q2 213 24 171Z",frost,ink,6)+
  house(168,172,1.02,"#C16438")+house(90,198,1.045,"#F5D698")+
  p("M31 199Q49 187 81 199Q113 210 147 189Q192 164 224 184L211 199Q164 231 46 216Z",frost)+
  p("M81 198Q82 206 116 212L98 222H140Q149 211 121 208L91 198Z",honey)+
  fir(38,220,.83)+fir(210,217,.98)+shine(90,51,1.18,honey)+shine(185,28,.88);

// 15. Red wool, pearl stitch and folded cuffs.
function mitten(x,y,a,flip){
  return at(x,y,a,1,g("scale("+flip+" 1)",
    p("M-36-54H37V-13Q49-36 63-26Q82-13 58 16L36 41Q26 79-4 79Q-42 78-43 34Z",fill("velvet"),ink,7)+
    p("M-32-42H31L25 2Q47-27 59-22Q72-11 54 7L27 35Q2 72-23 59Q-39 46-32-42Z",red)+
    l("M-29-13 -31 29Q-31 47-19 53M41-10Q53-24 58-15","#FF8C5B",5)+
    l("M27 19Q25 8 30-1",wine,5)+
    l("M-35-21H31M-34 44H27",honey,5)+
    l("M-33 38l6-5 7 5 7-5 7 5 7-5 7 5 7-5 7 5",cream,3.5)+
    flake(-3,5,1.05)+stitch("M-22 57Q11 75 27 47",honey,2.3)+
    r(-46,-75,93,46,14,frost,ink,6)+
    repeat(6,i=>l(`M${-32+i*13} -60v19`,"#BB9A6C",3.5))+
    p("M-42-56Q-48-78-29-73Q-19-83-8-74Q7-81 18-73Q39-83 43-57Z",white)));
}
const cord="M69 81C13 22 72-4 128 39S185 31 159 20C107 2 104 66 151 49S229 19 180 90";
const mittens=
  l(cord,ink,12)+l(cord,honey,6)+stitch(cord,cream,3)+
  mitten(86,147,-13,-1)+mitten(171,152,12,1)+shine(127,96,1.03)+shine(222,58,.75);

// 16. Snow on a kerosene lamp, with a warm trace of frost on the glass.
const lantern=g("translate(5 1) rotate(-8 128 136)",
  l("M65 118Q54 8 128 17Q204 11 192 117",ink,12)+l("M65 118Q54 8 128 17Q204 11 192 117",honey,5)+
  p("M58 93Q14 179 79 219H179Q240 172 198 93Z","#244D4A",ink,8)+
  l("M55 114Q30 181 88 211M201 120Q223 176 175 211",honey,4)+
  p("M71 87H186Q184 113 194 146Q205 191 160 210H97Q44 194 63 138Z",fire,brown,7)+
  c(129,145,89,fill("glow"))+
  p("M130 192Q84 189 104 142L111 153Q131 135 123 109Q186 181 130 192Z","#EC641E")+
  p("M129 194Q106 182 132 147Q156 184 129 194Z",white)+
  l("M70 152Q65 173 82 185M178 117Q201 172 176 184",white,6)+
  l("M71 107Q122 151 181 198M185 105Q159 151 73 200",brass,4.3)+
  p("M95 60H161L201 96H55Z",fill("enamel"),ink,7)+
  r(91,46,75,30,7,metallic,brown,5)+repeat(5,i=>r(99+13*i,52,7,14,3,brown))+
  r(49,86,159,24,8,fill("enamel"),ink,7)+l("M64 95H153",honey,5)+
  p("M47 94Q40 76 78 76Q95 67 118 78Q141 85 151 76Q183 63 207 82Q217 100 190 95Q175 89 171 105Q151 118 145 96Q124 91 119 98Q97 105 85 94Q75 89 70 100Q56 107 47 94Z",frost,ink,4)+
  l("M69 146Q68 119 81 113",cream,5)+
  p("M94 193H162Q201 202 194 228Q135 249 59 229Q53 205 94 193Z",fill("enamel"),ink,8)+
  l("M72 222Q121 232 186 222",honey,5)+r(90,188,77,17,6,metallic,brown,4)+c(129,210,13,metallic,brown,4))+
  sprig(90,208,185,.67)+sprig(101,208,200,.68)+berry(60,208)+berry(73,198)+berry(79,215)+shine(49,68,.93)+shine(219,69,1.05);

module.exports = [
  pocket, boots, arms, tips, compass, gift, vip, autoSell,
  boost, blizzard, bag, cashM, cashL, village, mittens, lantern,
].map((art,i)=>vignette(i+1,art));
