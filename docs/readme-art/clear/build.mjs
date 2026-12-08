// Rebuild the unmarked cover and its two optional framing/lighting studies.
import fs from 'node:fs';
import vm from 'node:vm';

const here = new URL('./', import.meta.url);
const read = file => fs.readFileSync(new URL(file, here), 'utf8');
const write = (file, data) => fs.writeFileSync(new URL(file, here), data);
const model = vm.runInNewContext(
  read('../comet/picker.html').match(/<script id="model">([\s\S]*?)<\/script>/)[1] + '\nstudyModel();'
);
const choice = {color:6, glow:5, font:7, distance:2, glass:0};
for (const [key,label] of Object.entries({color:'Аметист',glow:'Спектральное кольцо',font:'Archivo Black',distance:'Компактный'})) {
  if (model.groups.find(g=>g.id===key).choices[choice[key]][0]!==label) throw Error('Choice drift: '+key);
}
const scene = model.render('glass', 0, choice, '');
const frame = model.sceneView(scene);
const {ax,ay,bx,by}=model.geometry;
const clean=scene.art;
// This underlay sits behind the entire scene. It is nearly invisible on white and
// cannot tint the opaque app pixels, badge, island or housing on darker pages.
const backing='<g transform="matrix('+[ax,ay,bx,by,0,0].join(' ')+')"><path d="'+model.lensPath+'" fill="white" opacity=".12"/></g>';
const compactView=[frame[0]+8,frame[1]+24,frame[2]/1.25,frame[3]/1.25];
const descriptions=[
  ['clean','Чистая сцена','Полный срез и один цветовой акцент на Comet.','Clear glass','An exploded iPhone 15 Pro section. The visible Dynamic Island mask sits above a Comet logo. The app supplies the widget, which can appear in a screenshot.'],
  ['dark-legibility','Контраст на тёмном','На тёмной странице остров лучше отделяется от стекла. Сравните с чистым вариантом, переключая их при одном фоне.','Dark-page contrast','A neutral translucent underlay improves the contrast between the black Dynamic Island and the surrounding glass on a dark page.'],
  ['close-crop','Крупный план','При той же ширине логотип крупнее на 25%. В кадре остаётся фрагмент корпуса.','Closer crop','A 25 percent enlargement of the same perspective drawing centered on the island, the Comet widget and the near side buttons.']
];
const versions=[
  model.svg(frame,clean,descriptions[0][3],descriptions[0][4],true),
  model.svg(frame,backing+clean,descriptions[1][3],descriptions[1][4],true),
  model.svg(compactView,clean,descriptions[2][3],descriptions[2][4],true)
];
descriptions.forEach(([slug],i)=>write(slug+'.svg',versions[i]));

// A separate, optional front view. Both strips have the same portrait source width.
const header = model.nativeHeader(choice,false);
const w=780, left=18, strip=744;
const label=(y,s)=>'<text x="'+left+'" y="'+y+'" font-size="21" font-family="Helvetica Neue,Arial,sans-serif" font-weight="600" fill="#25272c">'+s+'</text>';
const proof=model.svg([0,0,w,364],
  '<rect width="780" height="364" fill="white"/>'+label(30,'iPhone 15 Pro · Simulator display')+
  '<use xlink:href="#nativeDisplay" transform="translate('+left+' 40) scale('+strip/1179+')"/>'+
  label(201,'Possible screenshot')+'<g transform="translate('+left+' 210) scale('+strip/393+')"><rect width="393" height="66" fill="white"/>'+header+'</g>',
  'On the display and in a possible screenshot',
  'Two equally scaled portrait screen crops. The first is a masked simulator view. The second combines the original time and status indicators with the Comet widget in the same position. Capture depends on iOS timing.',true,true);
write('capture-pair.svg',proof);

const files=versions.map((svg,i)=>({name:descriptions[i][1],note:descriptions[i][2],svg}));
const introduction=read('../../../README.md').match(/^## Features\s+([\s\S]*?)\n\s*\n!\[/m);
if(!introduction)throw Error('Missing opening Features paragraph');
const text=introduction[1].replace(/\s+/g,' ').trim();
const data={files,proof,introduction:text};
write('picker.html',read('gallery.html.in').replace('/*__STUDY_DATA__*/',()=>JSON.stringify(data).replace(/</g,'\\u003c')));
