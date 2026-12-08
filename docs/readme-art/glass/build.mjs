// Rebuild the static reflection studies and the standalone gallery with Node.
import fs from 'node:fs';
import vm from 'node:vm';

const here = new URL('./', import.meta.url);
const read = file => fs.readFileSync(new URL(file, here), 'utf8');
const write = (file, data) => fs.writeFileSync(new URL(file, here), data);
const modelSource = read('../comet/picker.html').match(/<script id="model">([\s\S]*?)<\/script>/)[1];
const model = vm.runInNewContext(modelSource + '\nstudyModel();');
const fixed = {color:6, glow:5, font:7, distance:2, glass:0};
for (const [key,label] of Object.entries({color:'Аметист',glow:'Спектральное кольцо',font:'Archivo Black',distance:'Компактный'})) {
  const group=model.groups.find(group=>group.id===key);
  if (group.choices[fixed[key]][0]!==label) throw Error('Unexpected base choice: '+key);
}

const path=(d,attrs)=>'<path d="'+d+'" '+attrs+'/>';
const group=(children,attrs='')=>'<g '+attrs+'>'+children+'</g>';
const n=v=>+v.toFixed(3);
const rect=(x,y,w,h,attrs)=>'<rect x="'+n(x)+'" y="'+n(y)+'" width="'+n(w)+'" height="'+n(h)+'" '+attrs+'/>';
const translated=(x,y,content)=>group(content,'transform="translate('+x+' '+y+')"');
function gradient(id,stops,x1='0%',y1='100%',x2='100%',y2='0%'){
  return '<linearGradient id="'+id+'" x1="'+x1+'" y1="'+y1+'" x2="'+x2+'" y2="'+y2+'">'+
    stops.map(([offset,color,opacity])=>'<stop offset="'+offset+'" stop-color="'+color+'" stop-opacity="'+opacity+'"/>').join('')+
    '</linearGradient>';
}
const blur=(id,sigma)=>'<filter id="'+id+'" x="-35%" y="-70%" width="170%" height="240%"><feGaussianBlur stdDeviation="'+sigma+'"/></filter>';
function pixels(rows,cell,ink){
  const blocks=[];
  rows.forEach((row,y)=>[...row].forEach((value,x)=>{
    if(ink[value]) blocks.push(rect(x*cell,y*cell,cell,cell,'fill="'+ink[value][0]+'" opacity="'+ink[value][1]+'"'));
  }));
  return blocks.join('');
}

// New, hand-drawn patterns. Every square is defined in the plane of the cover.
function block(){
  const ink={h:['#ffffff',.90],m:['#a4ced0',.79],s:['#63838c',.48]};
  const a=['..........hhmm','........hhmmss','......hhmmss..','..............',
           '...hhmmss...hm','.hhmmss...hmms','hmmss...hmms..'];
  const b=['......hhmm','....hhmmss','..hhmmss..','..........','hmms....hm','ms....hmms'];
  return translated(46,57,pixels(a,7.3,ink))+translated(248,118,pixels(b,6.4,ink))+
    translated(312,192,pixels(['..hmm','hmmss'],4.8,ink));
}

function polished(){
  const stair='M0 44h20v-8h20v-8h20v-8h20v-8h20V4h21v6h-15v8H86v8H66v8H46v8H26v8H0Z';
  const face=gradient('facetFace',[[0,'#92a7ad',.05],[.21,'#869ba4',.49],[.51,'#e5f1ee',.83],[.74,'#9bafb4',.38],[1,'#b7c3c4',.02]]);
  const bevel=gradient('facetLight',[[0,'white',.04],[.32,'white',.72],[.58,'white',.95],[1,'white',.03]]);
  const blade=path(stair,'fill="url(#facetFace)"')+path('M1 44h19v-8h20v-8h20v-8h20v-8h20V4h20','fill="none" stroke="url(#facetLight)" stroke-width="1.85"');
  return '<defs>'+face+bevel+blur('facetPenumbra',1.45)+'</defs>'+
    translated(47,64,group(path(stair,'fill="#6b8390" opacity=".34"'),'transform="translate(2.4 3)" filter="url(#facetPenumbra)"')+blade)+
    group(blade,'transform="translate(104 91) scale(.65)"')+
    group(blade,'transform="translate(278 150) scale(.40)" opacity=".65"');
}

function stipple(){
  const patches=[];
  let seed=814;
  const random=()=>{seed=(1664525*seed+1013904223)>>>0;return seed/4294967296;};
  function cluster(x,y,cell,len){
    let art='';
    for(let i=0;i<len;i++){
      const envelope=Math.sin(Math.PI*(i+.5)/len);
      for(let j=-2;j<4;j++){
        const d=Math.abs(j);
        const chance=Math.max(0,envelope*(1.12-.25*d));
        if(random()>chance)continue;
        const xx=(1.8*i+j)*cell, yy=(len-i)*cell;
        const shade=j<0?'#f8ffff':(j===0?'#c5dedf':'#708b96');
        const opacity=n((j<0?.85:.57)*(.4+.6*envelope));
        art+=rect(xx,yy,cell*.91,cell*.91,'fill="'+shade+'" opacity="'+opacity+'"');
      }
    }
    patches.push(translated(x,y,art));
  }
  cluster(211,57,4.0,21);cluster(57,128,3.5,13);
  return patches.join('');
}

function doubleReflection(){
  const dash='M0 56 48 30l15-3L9 55ZM69 20 101 3l14-3-36 19Z';
  const fade=gradient('ghostFade',[[0,'#72858c',.16],[.27,'#788d94',.58],[.72,'#b1bfc0',.63],[1,'#74888f',.08]]);
  const light=gradient('ghostLight',[[0,'#eaf6f3',.04],[.30,'white',.95],[.69,'white',.8],[1,'white',.07]]);
  const stroke=group(path(dash,'fill="url(#ghostFade)"'),'transform="translate(3 3)" filter="url(#backFocus)"')+
    path(dash,'fill="url(#ghostFade)"')+group(path(dash,'fill="url(#ghostLight)"'),'transform="translate(-.6 -1.5)"');
  return '<defs>'+fade+light+blur('backFocus',1.15)+'</defs>'+translated(221,76,stroke)+
    group(stroke,'transform="translate(260 96) scale(.65)"')+
    group(stroke,'transform="translate(49 142) scale(.54)" opacity=".70"');
}

function dispersion(){
  const blade='M0 55 42 30l13-2L99 3l15-3-51 32-13 2L8 54Z';
  const metallic=gradient('prismNeutral',[[0,'#6d7780',.10],[.24,'#75848d',.56],[.57,'#f8ffff',1],[.84,'#88989d',.44],[1,'#a8b7b9',.04]]);
  const cool=gradient('prismCool',[[0,'#78bcc4',0],[.30,'#69c1c9',.71],[.70,'#b4dce6',.81],[1,'#afd6dc',0]]);
  const warm=gradient('prismWarm',[[0,'#d7a67d',0],[.32,'#d6a78b',.67],[.70,'#dac0ae',.65],[1,'#dfc4ad',0]]);
  const shape=group(path(blade,'fill="url(#prismCool)"'),'transform="translate(-2.2 -.65)"')+
    group(path(blade,'fill="url(#prismWarm)"'),'transform="translate(2.5 1.4)"')+path(blade,'fill="url(#prismNeutral)"');
  return '<defs>'+metallic+cool+warm+'</defs>'+translated(58,62,shape)+
    group(shape,'transform="translate(105 93) scale(.57)"')+
    group(shape,'transform="translate(278 128) scale(.54)" opacity=".8"');
}

// A finite reflected window with broken rows. The penumbra is shared across
// the panes, so the pair reads as one light source even across the clear gaps.
function softWindow(){
  const panes='M0 51 41 29 62 26 19 51Z M49 24 84 5 102 2 65 23Z M40 56 74 37 86 35 50 55Z M82 31 109 16 117 15 91 30Z';
  const base=gradient('paneShade',[[0,'#839298',.06],[.24,'#687d86',.45],[.58,'#b3c2c7',.56],[.83,'#a4afb2',.34],[1,'#bcc6c8',.04]]);
  const front=gradient('paneLight',[[0,'#f0f8f6',.08],[.29,'white',.55],[.61,'white',.9],[1,'white',.08]]);
  const patch=group(path(panes,'fill="url(#paneShade)"'),'transform="translate(2.5 3.8)" filter="url(#paneSoft)"')+
    group(path(panes,'fill="url(#paneShade)"'),'filter="url(#paneFace)"')+
    group(path(panes,'fill="url(#paneLight)"'),'transform="translate(-1.3 -2.0)" filter="url(#paneFace)"');
  return '<defs>'+base+front+blur('paneSoft',3.3)+blur('paneFace',.85)+'</defs>'+
    translated(183,94,patch)+group(patch,'transform="translate(40 104) scale(.47)" opacity=".67"');
}

const designs=[
  ['block-glass','Блочное стекло','Крупные квадратные ступени и короткие голубоватые диагонали. Самый близкий к Minecraft вариант.',block],
  ['polished-steps','Полированная ступень','У ступенек есть светлая фаска и мягкая полутень. Силуэт остаётся пиксельным.',polished],
  ['dither','Рассыпающийся пиксель','Диагональная полоса набрана мелкими квадратами и распадается на отдельные точки.',stipple],
  ['double-image','Двойное отражение','Прерывистая диагональ и её чуть смещённая мягкая копия создают впечатление толщины стекла.',doubleReflection],
  ['prism','Призма','Узкая грань разделяет белое отражение на прохладную и тёплую кайму.',dispersion],
  ['soft-window','Световые секции','Четыре раздельных отражения складываются в рисунок окна. Мягкая полутень связывает его части.',softWindow],
].map(([file,name,note,make],i)=>({file,name,note,code:'G'+(i+1),ink:make()}));

const marker='<!-- REFLECTION -->';
const reference=model.render('glass',0,fixed,marker);
const frame=model.sceneView(reference);
// The marker is inside the existing lensSeat clip, above the clear base and
// below the native island. Shared chassis, lower plane and badge are reused.
const template=model.svg(frame,reference.art,'Comet — стекло','iPhone 15 Pro и аметистовый Comet в спектральном кольце. Отличается только отражение на стекле.',true);
if(template.split(marker).length!==2)throw Error('Missing reflection slot');
for(const design of designs){
  const art=reference.art.replace(marker,()=>design.ink);
  write(design.file+'.svg',model.svg(frame,art,design.name,design.note,true));
}

function sheet(){
  const [vx,vy,vw,vh]=frame;
  const w=1200,col=600,scale=552/vw,row=Math.ceil(vh*scale)+63,h=row*3+13;
  let board=rect(0,0,w,h,'fill="white"');
  // Draw the reflection on the same lens plane in each tile. The motifs stay
  // clear of the sensor and cut edge, so they can be composited on this base.
  board+='<defs><g id="commonScene">'+reference.art.replace(marker,'')+'</g></defs>';
  for(const [i,d] of designs.entries()){
    const x=(i%2)*col+20,y=Math.floor(i/2)*row+8;
    board+='<text x="'+x+'" y="'+(y+28)+'" fill="#22282b" font-family="Helvetica,Arial,sans-serif" font-size="24" font-weight="600">'+d.code+' · '+d.name+'</text>';
    const positioned=group(d.ink,'clip-path="url(#lensSeat)"');
    const {ax,ay,bx,by}=model.geometry;
    const onCover=group(positioned,'transform="matrix('+[ax,ay,bx,by,0,0].join(' ')+')"');
    board+=group('<use xlink:href="#commonScene"/>'+onCover,'transform="translate('+x+' '+(y+39)+') scale('+scale+') translate('+(-vx)+' '+(-vy)+')"');
  }
  return model.svg([0,0,w,h],board,'Шесть вариантов стекла','Сравнение одной сцены с шестью авторскими рисунками отражённого света.',true);
}
write('comparison.svg',sheet());

const focus=[[94,82],[107,92],[281,99],[281,106],[117,91],[241,123]];
const data={template,marker,frame,designs:designs.map(({file,...d},i)=>({...d,focus:model.P(...focus[i])}))};
const page=read('gallery.html.in').replace('/*__STUDY_DATA__*/',()=>JSON.stringify(data).replace(/</g,'\\u003c'));
write('picker.html',page);
