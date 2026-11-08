'use strict';
const {W,H,fonts,clone,element,line,words,layout,sample,normalize,number}=Folios;
const $=id=>document.getElementById(id);
const canvas=$('canvas'), stage=$('stage'), frame=$('frame'), toolbar=$('toolbar'), popup=$('popup');
const storageKey='folios.deck.v1';
let doc, initialNotice='';
try {const saved=localStorage.getItem(storageKey);doc=saved?normalize(JSON.parse(saved)):sample();}
catch {doc=sample();initialNotice='The previous browser copy could not be opened. Showing the sample deck.';}
let active=0, selected=new Set(), focusArea='film', mode='select', zoom='fit', showRulers=true, showNotes=true, showInspector=false, snapEnabled=true;
let past=[], future=[], gesture=null, editing=null, slideDrag=null, presenting=null, clip=null, timer, saveTimer;
const slide=()=>doc.slides[active];
const chosen=()=>slide().elements.filter(e=>selected.has(e.id));
const sole=()=>chosen().length===1?chosen()[0]:null;
const isForm=node=>node instanceof Element && !!node.closest('input,textarea,select,[contenteditable]');
const I={
 plus:'<path d="M12 5v14M5 12h14"/>', down:'<path d="m7 10 5 5 5-5"/>', undo:'<path d="M9 6 4 11l5 5M4 11h10a5 5 0 0 1 5 5"/>',redo:'<path d="m15 6 5 5-5 5m5-5H10a5 5 0 0 0-5 5"/>',
 print:'<path d="M7 8V3h10v5M6 16H4V9h16v7h-2M7 13h10v8H7zM16 11h1"/>', search:'<circle cx="10.5" cy="10.5" r="5.5"/><path d="m15 15 5 5"/>',select:'<path d="m5 3 13 10-6 1-3 5z"/>',
 text:'<rect x="4" y="4" width="16" height="16" rx="1"/><path d="M8 8h8m-4 0v8m-2 0h4"/>', image:'<rect x="3.5" y="4.5" width="17" height="15" rx="2"/><circle cx="8.5" cy="9" r="1"/><path d="m5 17 5-4 2 2 3-4 4 6"/>',
 shape:'<circle cx="9" cy="9" r="5"/><path d="M10 10h10v10H10z"/>',line:'<path d="m4 19 16-14"/><circle cx="4" cy="19" r="1"/><circle cx="20" cy="5" r="1"/>',
 fill:'<path d="m4 11 7-7 7 7-7 7zM8 2l4 5M3 22h16m1-7s-2 2-2 3a2 2 0 0 0 4 0c0-1-2-3-2-3z"/>', align:'<path d="M4 6h16M4 10h11M4 14h16M4 18h11"/>',
 format:'<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M15 5v14m3-10h1m-1 4h1"/>', check:'<path d="m6 12 4 4 8-8"/>',
 save:'<path d="M6 17a4 4 0 0 1 0-8 6 6 0 0 1 11-1 4.5 4.5 0 0 1 1 9h-3m-6-3 2 2 4-4"/>',
 spacing:'<path d="M6 4v16m-3-3 3 3 3-3M3 7l3-3 3 3m3-1h9m-9 6h9m-9 6h9"/>',
 bullets:'<path d="M9 6h12M9 12h12M9 18h12"/><circle cx="4" cy="6" r=".7"/><circle cx="4" cy="12" r=".7"/><circle cx="4" cy="18" r=".7"/>',
 more:'<circle cx="5" cy="12" r="1"/><circle cx="12" cy="12" r="1"/><circle cx="19" cy="12" r="1"/>'
};
const icon=name=>'<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round">'+I[name]+'</svg>';
const node=(tag,cl)=>{const el=document.createElement(tag);if(cl)el.className=cl;return el;};
function tool(action,label,markup,opts={}) {
  const b=node('button','tool'+(opts.on?' on':'')+(opts.text?' text':''));b.dataset.do=action;b.title=label;b.setAttribute('aria-label',label);b.innerHTML=markup;b.disabled=!!opts.disabled;return b;
}
function toast(message){clearTimeout(timer);$('toast').textContent=message;timer=setTimeout(()=>$('toast').textContent='',3200);}
function status(message,mark='save'){const el=$('save');el.replaceChildren();if(mark)el.insertAdjacentHTML('beforeend',icon(mark));const t=node('small');t.textContent=message;el.append(t);el.title=message;}
function save(){
  clearTimeout(saveTimer);
  try{localStorage.setItem(storageKey,JSON.stringify(doc));status('Saved locally');}
  catch{status('Browser storage full','');}
}
function scheduleSave(){clearTimeout(saveTimer);status('Saving…','');saveTimer=setTimeout(save,260);}
function snapshot(){return {doc:clone(doc),active};}
function record(previous){
  if(!previous||JSON.stringify(previous.doc)===JSON.stringify(doc))return false;
  past.push(previous);if(past.length>45)past.shift();future=[];scheduleSave();return true;
}
function change(fn){finishEdit();const previous=snapshot();fn();record(previous);render();}
function history(dir){
  finishEdit();
  const from=dir<0?past:future,to=dir<0?future:past;
  if(!from.length)return;
  to.push(snapshot());const state=from.pop();doc=state.doc;active=state.active;selected.clear();mode='select';render();scheduleSave();
}
const sizes=[['nw',0,0],['n',50,0],['ne',100,0],['e',100,50],['se',100,100],['s',50,100],['sw',0,100],['w',0,50]];
function applyGeometry(box,e) {
  box.style.left=(e.x/W*100)+'%';box.style.top=(e.y/H*100)+'%';
  box.style.width=(e.w/W*100)+'%';box.style.height=(e.h/H*100)+'%';
  box.style.transform=e.rotate?'rotate('+e.rotate+'deg)':'';
}
function drawObject(e, interactive){
  const box=node('div','obj'), ink=node('div','ink');
  box.dataset.kind=e.kind;applyGeometry(box,e);
  if(e.kind==='text'){
    box.style.fontFamily='"'+e.font+'", '+(['Georgia','Times New Roman'].includes(e.font)?'serif':'sans-serif');
    box.style.fontSize=(e.size/W*100)+'cqw';box.style.color=e.color;box.style.fontWeight=e.bold?'700':'400';
    box.style.fontStyle=e.italic?'italic':'normal';box.style.textDecoration=[e.underline?'underline':'',e.strike?'line-through':''].filter(Boolean).join(' ')||'none';
    box.style.textAlign=e.align;box.style.lineHeight=e.leading||1.16;
    if(e.list==='bullet'||e.list==='number'){
      const list=node(e.list==='bullet'?'ul':'ol','slide-list');
      for(const row of e.text.split('\n')){const li=node('li');li.textContent=row;list.append(li);}
      ink.append(list);
    }else ink.textContent=e.text;
  }else if(e.kind==='image'){
    const img=node('img');img.src=e.src;img.alt='';img.draggable=false;ink.append(img);
  }else if(e.kind==='line'){
    const shape=document.createElementNS('http://www.w3.org/2000/svg','svg');
    shape.setAttribute('viewBox','0 0 100 100');shape.setAttribute('preserveAspectRatio','none');shape.style.cssText='width:100%;height:100%;overflow:visible';
    const segment=document.createElementNS(shape.namespaceURI,'line');segment.setAttribute('x1','0');segment.setAttribute('y1','50');segment.setAttribute('x2','100');segment.setAttribute('y2','50');
    segment.setAttribute('stroke',e.stroke);segment.setAttribute('vector-effect','non-scaling-stroke');segment.style.strokeWidth=(e.strokeWidth/W*100)+'cqw';shape.append(segment);ink.append(shape);
  }else{
    ink.style.background=e.fill;ink.style.borderStyle='solid';ink.style.borderColor=e.stroke;ink.style.borderWidth=(e.strokeWidth/W*100)+'cqw';if(e.kind==='ellipse')ink.style.borderRadius='50%';
  }
  box.append(ink);
  if(interactive){
    box.dataset.eid=e.id;box.setAttribute('aria-label',e.kind==='text'?e.text.slice(0,80)||'Text box':e.kind);
    if(selected.has(e.id)){box.classList.add('selected');if(selected.size===1)for(const [name,x,y] of sizes){
      const h=node('span','handle '+name);h.dataset.handle=name;h.style.left=x+'%';h.style.top=y+'%';box.append(h);
    }}
  }
  return box;
}
function drawSlide(surface,s,interactive=false){surface.style.background=s.background;surface.replaceChildren(...s.elements.map(e=>drawObject(e,interactive)));}
function renderFilm(){
  const film=$('filmstrip'), offset=film.scrollTop, hadFocus=film.contains(document.activeElement)&&document.activeElement!==film;
  film.replaceChildren();
  doc.slides.forEach((s,i)=>{
    const b=node('button','thumb-row'+(i===active?' current':''));b.draggable=true;b.dataset.slide=i;b.setAttribute('aria-label','Slide '+(i+1));if(i===active)b.setAttribute('aria-current','true');
    const num=node('span','thumb-num');num.textContent=i+1;
    const thumb=node('span','thumb');thumb.setAttribute('aria-hidden','true');drawSlide(thumb,s);b.append(num,thumb);film.append(b);
  });
  film.scrollTop=offset;
  if(hadFocus)film.querySelector('[aria-current]')?.focus({preventScroll:true});
  $('count').textContent='Slide '+(active+1)+' of '+doc.slides.length;
}
function renderToolbar(){
  toolbar.replaceChildren();
  const add=(...buttons)=>toolbar.append(...buttons);
  const sep=()=>add(node('span','sep'));
  const e=sole(), texts=chosen().filter(x=>x.kind==='text'), t=texts[0];
  add(tool('search','Search commands',icon('search')),tool('new-slide','New slide (⌘M)',icon('plus')),tool('layouts','New slide with layout',icon('down')));sep();
  add(tool('undo','Undo (⌘Z)',icon('undo'),{disabled:!past.length}),tool('redo','Redo (⇧⌘Z)',icon('redo'),{disabled:!future.length}),tool('export','Print / Save as PDF',icon('print')));sep();
  add(tool('zoom','Zoom',(zoom==='fit'?'Fit':zoom+'%')+icon('down'),{text:true}),tool('select','Select',icon('select'),{on:mode==='select'}));sep();
  add(tool('insert-text','Text box',icon('text'),{on:mode==='text'}),tool('image','Insert image',icon('image')),tool('shapes','Shape',icon('shape')+icon('down')),tool('insert-line','Line',icon('line'),{on:mode==='line'}));sep();
  if(t){
    const ff=node('select');ff.dataset.prop='font';ff.setAttribute('aria-label','Font family');
    for(const name of fonts){const option=node('option');option.value=name;option.textContent=name;ff.append(option);}ff.value=t.font;
    const fs=node('input');fs.type='number';fs.min=6;fs.max=400;fs.value=t.size;fs.dataset.prop='size';fs.setAttribute('aria-label','Font size');
    add(ff,fs,tool('bold','Bold (⌘B)','<b>B</b>',{on:t.bold}),tool('italic','Italic (⌘I)','<i>I</i>',{on:t.italic}),tool('underline','Underline (⌘U)','<u>U</u>',{on:t.underline}),tool('text-color','Text color','<strong style="border-bottom:3px solid '+t.color+'">A</strong>'),tool('align-text','Text alignment',icon('align')+icon('down')),tool('line-spacing','Line spacing',icon('spacing')+icon('down')),tool('list-options','Lists',icon('bullets')+icon('down'),{on:t.list!=='none'}));
  }else if(e){
    if(e.kind==='rect'||e.kind==='ellipse')add(tool('fill-color','Fill color',icon('fill')));
    if(e.kind!=='image')add(tool('stroke-color','Border color',icon('line')));
    add(tool('arrange-options','Arrange', 'Arrange'+icon('down'),{text:true}));
  }else{
    add(tool('background','Background','Background',{text:true}),tool('apply-layouts','Layout','Layout'+icon('down'),{text:true}),tool('themes','Theme','Theme'+icon('down'),{text:true}));
  }
  add(node('span','format-space'),tool('inspector','Format options',icon('format'),{on:showInspector}));
}
function renderInspector(){
  const panel=$('inspector');panel.hidden=!showInspector;if(!showInspector)return;
  panel.replaceChildren();
  const head=node('h2');head.textContent='Format options';head.append(tool('inspector','Close format options','×'));panel.append(head);
  const section=title=>{const s=node('section'),h=node('h3');h.textContent=title;s.append(h);panel.append(s);return s;};
  const field=(container,label,prop,value,type='number')=>{const l=node('label');l.textContent=label;const i=node('input');i.type=type;i.value=value;i.dataset.prop=prop;l.append(i);container.append(l);};
  const e=sole();
  if(!e){
    const s=section(selected.size?'Multiple objects':'Slide');
    if(!selected.size)field(s,'Background','background',slide().background,'color');
    else for(const [action,label] of [['align-left','Align left'],['align-center','Center'],['align-right','Align right'],['align-top','Align top'],['align-middle','Middle'],['align-bottom','Align bottom']]){
      s.append(tool(action,label,label,{text:true}));
    }
    return;
  }
  const s=section('Size and position'),grid=node('div','fields');s.append(grid);
  for(const [label,prop] of [['X','x'],['Y','y'],['Width','w'],['Height','h'],['Rotation °','rotate']])field(grid,label,prop,Math.round(e[prop]*10)/10);
  if(e.kind==='text'){const f=section('Text');field(f,'Color','color',e.color,'color');}
  if(['rect','ellipse','line'].includes(e.kind)){
    const f=section('Appearance'),g=node('div','fields');f.append(g);
    if(e.kind!=='line')field(g,'Fill','fill',e.fill,'color');
    field(g,'Border','stroke',e.stroke,'color');field(g,'Border width','strokeWidth',e.strokeWidth);
  }
  const a=section('Order');a.append(tool('front','Bring to front','Bring to front',{text:true}),tool('back','Send to back','Send to back',{text:true}));
}
function resize(){
  const iw=stage.clientWidth,ih=stage.clientHeight;
  const availW=Math.max(70,iw-(showRulers?86:52)),availH=Math.max(40,ih-(showRulers?82:48));
  const w=zoom==='fit'?Math.min(availW,availH*W/H):W*zoom/100;
  frame.style.width=w+'px';frame.style.height=(w*H/W)+'px';
  frame.style.marginLeft=w>availW?'42px':'';frame.style.marginRight=w>availW?'42px':'';
  frame.style.marginTop=w*H/W>availH?'37px':'';frame.style.marginBottom=w*H/W>availH?'37px':'';
}
function render(){
  if(editing)return;
  if(document.activeElement!==$('title'))$('title').value=doc.title;
  document.title=doc.title+' · Folios';
  if(document.activeElement!==$('notes'))$('notes').value=slide().notes;
  $('notes-pane').hidden=!showNotes;$('ruler-h').hidden=$('ruler-v').hidden=!showRulers;
  canvas.style.cursor=mode==='select'?'':'crosshair';
  renderFilm();drawSlide(canvas,slide(),true);renderToolbar();renderInspector();resize();
}
function selectSlide(i,focus=true){
  finishEdit();active=Math.max(0,Math.min(i,doc.slides.length-1));selected.clear();mode='select';focusArea='film';render();
  const current=$('filmstrip').querySelector('[aria-current]');
  if(focus)current?.focus({preventScroll:true});
  current?.scrollIntoView({block:'nearest'});
}
const menus={
 File:[['New presentation','new-deck'],['Open Folios deck…','open','⌘O'],['Download Folios deck','download','⌘S'],null,['Export PDF…','export','⌘P'],['Open sample deck','sample']],
 Edit:[['Undo','undo','⌘Z'],['Redo','redo','⇧⌘Z'],null,['Cut','cut','⌘X'],['Copy','copy','⌘C'],['Paste','paste','⌘V'],['Duplicate','duplicate','⌘D'],['Delete','delete'],['Select all objects','select-all','⌘A']],
 View:[['Slideshow','present'],['Present from beginning','present-first'],null,['Zoom to fit','zoom-fit'],['Zoom to 100%','zoom-100'],['Toggle rulers','rulers'],['Toggle speaker notes','notes'],['Toggle format options','inspector']],
 Insert:[['Text box','insert-text'],['Image…','image'],['Rectangle','insert-rect'],['Ellipse','insert-ellipse'],['Line','insert-line'],['New slide','new-slide','⌘M']],
 Format:[['Bold','bold','⌘B'],['Italic','italic','⌘I'],['Underline','underline','⌘U'],['Strikethrough','strike'],null,['Line spacing','line-spacing'],['Lists','list-options'],['Align text left','text-left'],['Center text','text-center'],['Align text right','text-right'],['Justify text','text-justify'],['Format options','inspector']],
 Slide:[['New slide','new-slide','⌘M'],['Duplicate slide','duplicate-slide'],['Delete slide','delete-slide'],null,['Move slide up','slide-up'],['Move slide down','slide-down'],['Change background…','background'],['Apply layout…','apply-layouts']],
 Arrange:[['Bring to front','front'],['Bring forward','forward'],['Send backward','backward'],['Send to back','back'],null,['Align left','align-left'],['Align center','align-center'],['Align right','align-right'],['Align top','align-top'],['Align middle','align-middle'],['Align bottom','align-bottom']],
 Tools:[['Search commands','search'],['Toggle snap guides','snap']],
 Help:[['Keyboard shortcuts','shortcuts'],['About Folios','about'],['Download native Mac build brief','native-brief']]
};
function showMenu(anchor,items){
  popup.replaceChildren();
  for(const item of items){
    if(!item){popup.append(node('hr'));continue;}
    const [label,action,key]=item,b=node('button','menuitem');b.dataset.do=action;b.textContent=label;
    if(key){const k=node('kbd');k.textContent=key;b.append(k);}
    if(['bold','italic','underline','strike','line-spacing','list-options','text-left','text-center','text-right','text-justify'].includes(action))b.disabled=!chosen().some(e=>e.kind==='text');
    if(['front','forward','backward','back','copy','cut'].includes(action))b.disabled=!chosen().length;
    if(action.startsWith('align-'))b.disabled=chosen().length<2;
    if(action==='undo')b.disabled=!past.length;if(action==='redo')b.disabled=!future.length;
    popup.append(b);
  }
  positionPopup(anchor);
}
function positionPopup(anchor){
  const r=anchor?.getBoundingClientRect()??{left:40,bottom:100,top:70};
  popup.hidden=false;const width=popup.offsetWidth,height=popup.offsetHeight;
  popup.style.left=Math.max(6,Math.min(innerWidth-width-6,r.left))+'px';
  popup.style.top=(r.bottom+4+height<=innerHeight-6?r.bottom+4:Math.max(6,r.top-height-4))+'px';
}
function hideMenu(){popup.hidden=true;}
const palette=['#ffffff','#f5f1e3','#e0edaa','#d3e3fd','#fce8e6','#fff3cc','#eeeeee','#202124','#183f34','#234bc5','#1a73e8','#a50e0e','#e37400','#8e24aa','#526273','#517b57','#82a78e','#89a9ef','#f28b82','#fbbc04','#a142f4'];
function colorMenu(anchor,prop){
  popup.replaceChildren();
  const grid=node('div','palette');
  for(const c of palette){const b=node('button');b.style.setProperty('--swatch',c);b.style.background=c;b.title=c;b.setAttribute('aria-label',c);b.dataset.do='swatch';b.dataset.prop=prop;b.dataset.value=c;grid.append(b);}
  const l=node('label');l.textContent='Custom color ';l.style.cssText='display:flex;align-items:center;gap:8px;margin:6px';
  const input=node('input');input.type='color';input.value=prop==='background'?slide().background:chosen().find(e=>e[prop])?.[prop]??'#ffffff';input.dataset.prop=prop;l.append(input);popup.append(grid,l);positionPopup(anchor);
}
const layoutItems=[['Blank','blank'],['Title slide','title'],['Title and body','body'],['Title and two columns','two']];
const themes={paper:['#f5f1e3','#223b32','#517b57','Georgia'],studio:['#ffffff','#202124','#d3e3fd','Arial'],pine:['#183f34','#f5f1e3','#e0edaa','Georgia'],ink:['#192944','#ffffff','#6e9dff','Arial']};
function dialog(title,body){
  const wrap=$('dialog-content'), h=node('h2');h.textContent=title;wrap.replaceChildren(h);
  if(typeof body==='string'){const p=node('p');p.textContent=body;wrap.append(p);}else wrap.append(body);
  $('dialog').showModal();
}
function newSlide(kind='blank'){change(()=>{doc.slides.splice(++active,0,layout(kind));selected.clear();focusArea='film';mode='select';});selectSlide(active);}
function duplicateSlide(){
  change(()=>{const s=clone(slide());s.id=Folios.id();s.elements.forEach(e=>e.id=Folios.id());doc.slides.splice(++active,0,s);selected.clear();focusArea='film';});selectSlide(active);
}
function deleteSlide(){
  change(()=>{if(doc.slides.length===1)doc.slides=[layout('blank')];else doc.slides.splice(active,1);active=Math.min(active,doc.slides.length-1);selected.clear();});selectSlide(active);
}
function reorder(from,to){
  if(from===to||to<0||to>=doc.slides.length)return;
  const current=slide().id;
  change(()=>{const [s]=doc.slides.splice(from,1);doc.slides.splice(to,0,s);active=doc.slides.findIndex(item=>item.id===current);});
}
function setMode(next){mode=next;canvas.style.cursor=next==='select'?'':'crosshair';renderToolbar();stage.focus({preventScroll:true});}
function deleteObjects(){if(!selected.size)return;change(()=>{slide().elements=slide().elements.filter(e=>!selected.has(e.id));selected.clear();});}
function pasteObjects(items,offset=20){
  if(!items?.length)return;
  change(()=>{const added=clone(items).map(e=>({...e,id:Folios.id(),x:e.x+offset,y:e.y+offset}));slide().elements.push(...added);selected=new Set(added.map(e=>e.id));focusArea='canvas';});stage.focus({preventScroll:true});
}
function setProp(prop,value){
  if(prop==='background'){change(()=>slide().background=value);return;}
  if(!selected.size)return;
  const style=['font','size','color','align','bold','italic','underline','strike','leading','list'];
  const range={size:[6,400],leading:[0.8,3],x:[-W*2,W*3],y:[-H*2,H*3],w:[1,W*4],h:[1,H*4],rotate:[-360,360],strokeWidth:[0,20]};
  change(()=>{for(const e of chosen()){
    if(style.includes(prop)&&e.kind!=='text')continue;
    const next=range[prop]?number(Number(value),e[prop],...range[prop]):value;
    if(e.kind==='image'&&prop==='w')e.h=Math.min(H*4,e.h*next/e.w);
    if(e.kind==='image'&&prop==='h')e.w=Math.min(W*4,e.w*next/e.h);
    e[prop]=next;
  }});
}
function orderObjects(how){
  if(!selected.size)return;
  change(()=>{
    const a=slide().elements;
    if(how==='front'||how==='back'){
      const on=a.filter(e=>selected.has(e.id)),off=a.filter(e=>!selected.has(e.id));slide().elements=how==='front'?[...off,...on]:[...on,...off];return;
    }
    const step=how==='forward'?1:-1;
    for(let i=step===1?a.length-2:1;i>=0&&i<a.length;i-=step)if(selected.has(a[i].id)&&!selected.has(a[i+step].id))[a[i],a[i+step]]=[a[i+step],a[i]];
  });
}
function alignObjects(how){
  const items=chosen();if(items.length<2)return;
  const l=Math.min(...items.map(e=>e.x)),r=Math.max(...items.map(e=>e.x+e.w)),t=Math.min(...items.map(e=>e.y)),b=Math.max(...items.map(e=>e.y+e.h));
  change(()=>{for(const e of items){
    if(how==='left')e.x=l;if(how==='right')e.x=r-e.w;if(how==='center')e.x=(l+r-e.w)/2;
    if(how==='top')e.y=t;if(how==='bottom')e.y=b-e.h;if(how==='middle')e.y=(t+b-e.h)/2;
  }});
}
function download(){
  save();
  const url=URL.createObjectURL(new Blob([JSON.stringify(doc,null,2)],{type:'application/json'})), a=node('a');
  a.href=url;a.download=(doc.title.trim().replace(/[\\/:*?"<>|]/g,'-')||'Untitled presentation')+'.folios';a.click();setTimeout(()=>URL.revokeObjectURL(url),1500);toast('Folios deck downloaded');
}
function replaceDeck(next){change(()=>{doc=next;active=0;selected.clear();mode='select';});selectSlide(0,false);}
async function openDeck(file){
  if(!file)return;
  try{if(file.size>25000000)throw Error('This file is too large for the preview.');replaceDeck(normalize(JSON.parse(await file.text())));toast('Opened '+doc.title);}
  catch(e){toast(e instanceof SyntaxError?'This file is not a readable Folios deck.':e.message);}
}
async function addImage(file,position){
  if(!file)return;
  if(!/^image\/(png|jpeg|webp|gif|avif)$/.test(file.type)||file.size>7_000_000){toast('Choose a PNG, JPEG, WebP, GIF, or AVIF under 7 MB.');return;}
  const destination=slide().id;
  try{
    const reader=new FileReader(),src=await new Promise((resolve,reject)=>{reader.onload=()=>resolve(reader.result);reader.onerror=reject;reader.readAsDataURL(file);});
    const img=new Image();img.src=src;await img.decode();
    if(slide().id!==destination){toast('Switch to the original slide and insert the image again.');return;}
    const factor=Math.min(560/img.naturalWidth,420/img.naturalHeight,1),w=img.naturalWidth*factor,h=img.naturalHeight*factor;
    const e=element('image',{src,w,h,x:position?Math.min(position.x,W-w):(W-w)/2,y:position?Math.min(position.y,H-h):(H-h)/2});
    change(()=>{slide().elements.push(e);selected=new Set([e.id]);focusArea='canvas';});stage.focus({preventScroll:true});
  }catch{toast('That image could not be opened.');}
}
function startShow(index){
  finishEdit();hideMenu();presenting=index;$('presenter').hidden=false;drawShow();$('presenter').focus();
  const el=$('presenter');if(el.requestFullscreen)el.requestFullscreen().catch(()=>{});
}
function drawShow(){
  drawSlide($('present-slide'),doc.slides[presenting]);
  $('present-count').textContent=(presenting+1)+' / '+doc.slides.length;
  $('presenter').querySelector('[data-do="prev-present"]').disabled=presenting===0;
  $('presenter').querySelector('[data-do="next-present"]').disabled=presenting===doc.slides.length-1;
}
function endShow(){
  if(presenting===null)return;
  const index=presenting;presenting=null;$('presenter').hidden=true;
  if(document.fullscreenElement===$('presenter'))document.exitFullscreen().catch(()=>{});
  selectSlide(index,false);stage.focus();
}
async function printDeck(){
  finishEdit();hideMenu();
  const print=$('print-deck');print.replaceChildren(...doc.slides.map(s=>{const p=node('div','print-slide');drawSlide(p,s);return p;}));
  await Promise.allSettled(Array.from(print.querySelectorAll('img'),img=>img.decode()));
  window.print();
}
function beginEdit(e){
  if(!e||e.kind!=='text')return;
  selected=new Set([e.id]);focusArea='canvas';render();
  const box=canvas.querySelector('[data-eid="'+e.id+'"]'),ink=box.firstElementChild;
  editing={e,ink,previous:snapshot()};
  ink.textContent=e.text;
  box.classList.add('editing');ink.contentEditable='plaintext-only';if(ink.contentEditable==='inherit')ink.contentEditable='true';
  ink.setAttribute('role','textbox');ink.setAttribute('aria-multiline','true');ink.spellcheck=true;ink.focus();
  const range=document.createRange();range.selectNodeContents(ink);range.collapse(false);
  const selection=getSelection();selection.removeAllRanges();selection.addRange(range);
}
function finishEdit(cancel=false){
  if(!editing)return;
  const {e,ink,previous}=editing;editing=null;
  e.text=cancel?e.text:ink.innerText.slice(0,20000);
  record(previous);render();
}
const point=ev=>{const r=canvas.getBoundingClientRect();return {x:(ev.clientX-r.left)*W/r.width,y:(ev.clientY-r.top)*H/r.height};};
function rect(a,b){return {x:Math.min(a.x,b.x),y:Math.min(a.y,b.y),w:Math.abs(b.x-a.x),h:Math.abs(b.y-a.y)};}
const guideLayer=$('guides');
function drawGuides(values){
  guideLayer.replaceChildren();
  for(const [axis,pos] of values){const g=node('div','guide '+axis);g.style[axis==='x'?'left':'top']=(pos/(axis==='x'?W:H)*100)+'%';guideLayer.append(g);}
}
function drawMarquee(bounds){
  guideLayer.replaceChildren();
  const g=node('div','marquee');applyGeometry(g,bounds);guideLayer.append(g);
}
function nearest(targets,values,threshold){
  let best=null;
  for(const target of targets)for(const value of values){
    const offset=target-value;
    if(Math.abs(offset)<threshold&&(!best||Math.abs(offset)<Math.abs(best.offset)))best={target,offset};
  }
  return best;
}
function moveSelected(g,dx,dy,free){
  const {original,group}=g;
  const marker=[];
  if(snapEnabled&&!free){
    const x=[0,W/2,W],y=[0,H/2,H];
    for(const e of slide().elements)if(!selected.has(e.id)){x.push(e.x,e.x+e.w/2,e.x+e.w);y.push(e.y,e.y+e.h/2,e.y+e.h);}
    const limit=6*W/canvas.clientWidth;
    const sx=nearest(x,[group.x+dx,group.x+group.w/2+dx,group.x+group.w+dx],limit);
    const sy=nearest(y,[group.y+dy,group.y+group.h/2+dy,group.y+group.h+dy],limit);
    if(sx){dx+=sx.offset;marker.push(['x',sx.target]);}
    if(sy){dy+=sy.offset;marker.push(['y',sy.target]);}
  }
  drawGuides(marker);
  for(const {e,before,box} of original){e.x=number(before.x+dx,before.x,-W*2,W*3);e.y=number(before.y+dy,before.y,-H*2,H*3);applyGeometry(box,e);}
}
function resizeObject(g,dx,dy,lock){
  const {e,before:b,box}=g.original[0],angle=b.rotate*Math.PI/180,c=Math.cos(angle),s=Math.sin(angle);
  const x=dx*c+dy*s,y=-dx*s+dy*c;
  const hx=g.handle.includes('w')?-1:g.handle.includes('e')?1:0;
  const hy=g.handle.includes('n')?-1:g.handle.includes('s')?1:0;
  let w=number(b.w+hx*x,b.w,12,W*4),h=number(b.h+hy*y,b.h,6,H*4);
  if(lock||e.kind==='image'){
    const factor=hx&&hy?(Math.abs(w/b.w-1)>Math.abs(h/b.h-1)?w/b.w:h/b.h):hx?w/b.w:h/b.h;
    const fit=number(factor,1,Math.max(12/b.w,6/b.h),Math.min(W*4/b.w,H*4/b.h));
    w=b.w*fit;h=b.h*fit;
  }
  const cx=hx*(w-b.w)/2,cy=hy*(h-b.h)/2;
  e.x=number(b.x+b.w/2+cx*c-cy*s-w/2,b.x,-W*2,W*3);e.y=number(b.y+b.h/2+cx*s+cy*c-h/2,b.y,-H*2,H*3);e.w=w;e.h=h;
  applyGeometry(box,e);
}
let lastClick=null;
canvas.addEventListener('pointerdown',ev=>{
  if(ev.button!==0||gesture)return;
  if(editing&&editing.ink.contains(ev.target))return;
  const hit=ev.target.closest('[data-eid]'), hitId=hit?.dataset.eid, handle=ev.target.dataset.handle;
  ev.preventDefault();finishEdit();hideMenu();stage.focus({preventScroll:true});focusArea='canvas';
  const start=point(ev);
  const hitObject=slide().elements.find(e=>e.id===hitId);
  if(mode==='select'&&!handle&&!ev.shiftKey&&hitObject?.kind==='text'&&lastClick?.id===hitId&&performance.now()-lastClick.time<360&&Math.hypot(lastClick.x-ev.clientX,lastClick.y-ev.clientY)<7){
    lastClick=null;beginEdit(hitObject);return;
  }
  lastClick=null;
  if(mode!=='select'){
    gesture={type:'create',kind:mode,start,id:ev.pointerId};
  }else if(hitObject){
    if(!handle){
      if(ev.shiftKey){if(selected.has(hitId)){selected.delete(hitId);render();return;}selected.add(hitId);}
      else if(!selected.has(hitId))selected=new Set([hitId]);
      render();
    }
    const original=chosen().map(e=>({e,before:{...e},box:canvas.querySelector('[data-eid="'+e.id+'"]')}));
    const l=Math.min(...original.map(({e})=>e.x)),t=Math.min(...original.map(({e})=>e.y));
    const r=Math.max(...original.map(({e})=>e.x+e.w)),b=Math.max(...original.map(({e})=>e.y+e.h));
    gesture={type:handle?'resize':'move',handle,start,original,group:{x:l,y:t,w:r-l,h:b-t},previous:snapshot(),id:ev.pointerId,hitId};
  }else{
    if(!ev.shiftKey)selected.clear();render();gesture={type:'marquee',start,id:ev.pointerId,existing:new Set(selected)};
  }
  canvas.setPointerCapture(ev.pointerId);
});
canvas.addEventListener('pointermove',ev=>{
  const g=gesture;if(!g||g.id!==ev.pointerId)return;
  const p=point(ev),dx=p.x-g.start.x,dy=p.y-g.start.y;
  if(!g.moved&&Math.hypot(dx,dy)<4*W/canvas.clientWidth)return;g.moved=true;
  if(g.type==='move')moveSelected(g,dx,dy,ev.altKey);
  if(g.type==='resize')resizeObject(g,dx,dy,ev.shiftKey);
  if(g.type==='marquee'||g.type==='create')drawMarquee(rect(g.start,p));
});
function finishGesture(ev,cancel){
  const g=gesture;if(!g||g.id!==ev.pointerId)return;
  gesture=null;drawGuides([]);
  if(cancel){
    if(g.previous){doc=g.previous.doc;active=g.previous.active;}
    render();return;
  }
  const p=point(ev);
  if(g.type==='move'||g.type==='resize'){
    if(g.moved)record(g.previous);
    else if(g.type==='move')lastClick={id:g.hitId,time:performance.now(),x:ev.clientX,y:ev.clientY};
    render();return;
  }
  const b=rect(g.start,p);
  if(g.type==='marquee'){
    if(g.moved){selected=g.existing;for(const e of slide().elements)if(e.x<b.x+b.w&&e.x+e.w>b.x&&e.y<b.y+b.h&&e.y+e.h>b.y)selected.add(e.id);}
    render();return;
  }
  const defaults={text:[340,100],rect:[230,150],ellipse:[190,140],line:[200,8]};
  const [w,h]=defaults[g.kind];
  let geo=g.moved?{...b,w:Math.max(b.w,12),h:Math.max(b.h,8)}:{...g.start,w,h};
  if(g.kind==='line'&&g.moved){
    const dx=p.x-g.start.x,dy=p.y-g.start.y,len=Math.hypot(dx,dy);
    geo={x:(p.x+g.start.x-len)/2,y:(p.y+g.start.y-8)/2,w:len,h:8,rotate:Math.atan2(dy,dx)*180/Math.PI};
  }
  if(g.kind==='text')geo.h=Math.max(geo.h,48);
  const e=g.kind==='line'?line(geo):element(g.kind,geo);
  change(()=>{slide().elements.push(e);selected=new Set([e.id]);mode='select';});
  if(g.kind==='text')beginEdit(e);
}
canvas.addEventListener('pointerup',ev=>finishGesture(ev,false));
canvas.addEventListener('pointercancel',ev=>finishGesture(ev,true));
canvas.addEventListener('lostpointercapture',ev=>finishGesture(ev,true));
canvas.addEventListener('focusout',ev=>{
  if(editing&&!editing.ink.contains(ev.relatedTarget)&&!ev.relatedTarget?.closest('button, [data-prop]'))finishEdit();
});
canvas.addEventListener('contextmenu',ev=>{
  if(editing)return;
  const hit=ev.target.closest('[data-eid]');if(!hit)return;
  ev.preventDefault();if(!selected.has(hit.dataset.eid)){selected=new Set([hit.dataset.eid]);render();}
  focusArea='canvas';
  showMenu({getBoundingClientRect:()=>({left:ev.clientX,bottom:ev.clientY,top:ev.clientY})},[...menus.Edit.slice(3,8),null,...menus.Arrange.slice(0,4)]);
});
const film=$('filmstrip');
film.addEventListener('dragstart',ev=>{
  const b=ev.target.closest('[data-slide]');if(!b)return;
  slideDrag=Number(b.dataset.slide);ev.dataTransfer.effectAllowed='move';ev.dataTransfer.setData('text/x-folios-slide',b.dataset.slide);
});
film.addEventListener('dragover',ev=>{
  if(slideDrag===null)return;ev.preventDefault();ev.dataTransfer.dropEffect='move';
  film.querySelector('.over')?.classList.remove('over');ev.target.closest('[data-slide]')?.classList.add('over');
});
film.addEventListener('drop',ev=>{
  if(slideDrag===null)return;ev.preventDefault();
  const b=ev.target.closest('[data-slide]');if(b)reorder(slideDrag,Number(b.dataset.slide));slideDrag=null;
});
film.addEventListener('dragend',()=>{slideDrag=null;film.querySelector('.over')?.classList.remove('over');});
film.addEventListener('contextmenu',ev=>{
  const b=ev.target.closest('[data-slide]');if(!b)return;ev.preventDefault();
  selectSlide(Number(b.dataset.slide));
  showMenu({getBoundingClientRect:()=>({left:ev.clientX,bottom:ev.clientY,top:ev.clientY})},menus.Slide);
});
stage.addEventListener('dragover',ev=>{if(!ev.dataTransfer.types.includes('Files'))return;ev.preventDefault();ev.dataTransfer.dropEffect='copy';stage.classList.add('drop-image');});
stage.addEventListener('dragleave',ev=>{if(!stage.contains(ev.relatedTarget))stage.classList.remove('drop-image');});
stage.addEventListener('drop',ev=>{if(!ev.dataTransfer.files.length)return;ev.preventDefault();stage.classList.remove('drop-image');const p=point(ev);addImage(ev.dataTransfer.files[0],{x:Math.max(0,p.x),y:Math.max(0,p.y)});});
$('image-file').addEventListener('change',ev=>{addImage(ev.target.files[0]);ev.target.value='';});
$('deck-file').addEventListener('change',ev=>{openDeck(ev.target.files[0]);ev.target.value='';});
for(const [id,get,set] of [['title',()=>doc.title,v=>doc.title=v||'Untitled presentation'],['notes',()=>slide().notes,v=>slide().notes=v]]){
  const field=$(id);let previous;
  field.addEventListener('focus',()=>previous=snapshot());
  field.addEventListener('input',()=>{set(field.value.slice(0,id==='title'?110:20000));scheduleSave();if(id==='title')document.title=get()+' · Folios';});
  field.addEventListener('blur',()=>{record(previous);field.value=get();toolbar.querySelector('[data-do=undo]').disabled=!past.length;toolbar.querySelector('[data-do=redo]').disabled=!future.length;});
  if(id==='title')field.addEventListener('keydown',ev=>{if(ev.key==='Enter'){ev.preventDefault();field.blur();}});
}
function searchCommands(anchor){
  popup.replaceChildren();
  const input=node('input');input.type='search';input.placeholder='Search menus';input.setAttribute('aria-label','Search commands');input.style.cssText='width:100%;min-width:220px;margin:3px 0 5px;padding:7px;border:1px solid #d6dce6;border-radius:4px';
  const results=node('div');popup.append(input,results);
  const commands=[...new Map(Object.values(menus).flat().filter(Boolean).map(entry=>[entry[1],entry])).values()];
  const show=()=>{const matches=commands.filter(([label])=>label.toLowerCase().includes(input.value.toLowerCase())).slice(0,10);
    results.replaceChildren(...matches.map(([label,action])=>{const b=node('button','menuitem');b.dataset.do=action;b.textContent=label;return b;}));
    if(!matches.length){const p=node('p');p.textContent='No matching commands';results.append(p);}
  };
  input.addEventListener('input',show);
  input.addEventListener('keydown',ev=>{if(ev.key==='Enter'){ev.preventDefault();results.querySelector('button')?.click();}});
  show();positionPopup(anchor);input.focus();
}
function copyObjects(cut=false){
  if(!chosen().length)return;
  clip=clone(chosen());if(cut)deleteObjects();toast(cut?'Cut objects':'Copied objects');
}
function act(action,b){
  if(editing&&b){const position=b.getBoundingClientRect();const data=b.dataset;b={dataset:data,getBoundingClientRect:()=>position};}
  if(action!=='swatch')finishEdit();
  if(action.startsWith('layout-new-')){newSlide(action.slice(11));return;}
  if(action.startsWith('layout-apply-')){
    const next=layout(action.slice(13)),same=next.elements.length===0;
    if(!same)change(()=>{slide().elements.push(...next.elements);selected=new Set(next.elements.map(e=>e.id));focusArea='canvas';});
    else toast('Blank layout adds no placeholders');
    return;
  }
  if(action.startsWith('leading-')){setProp('leading',Number(action.slice(8)));return;}
  if(action.startsWith('list-')&&action!=='list-options'){setProp('list',action.slice(5));return;}
  if(action.startsWith('theme-')){
    const [background,color,fill,font]=themes[action.slice(6)];
    change(()=>{for(const s of doc.slides){s.background=background;for(const e of s.elements){
      if(e.kind==='text')Object.assign(e,{color,font});
      else if(e.kind==='line')e.stroke=color;
      else if(e.kind!=='image')e.fill=fill;
    }}});
    toast('Theme applied to all slides');return;
  }
  if(action.startsWith('zoom-')){zoom=action==='zoom-fit'?'fit':Number(action.slice(5));renderToolbar();resize();return;}
  if(action.startsWith('text-')&&action!=='text-color'){setProp('align',action.slice(5));return;}
  if(action.startsWith('align-')&&action!=='align-text'){alignObjects(action.slice(6));return;}
  switch(action){
    case 'new-deck':replaceDeck({version:1,title:'Untitled presentation',slides:[layout('title')]});$('title').focus();$('title').select();break;
    case 'open':$('deck-file').click();break;
    case 'download':download();break;
    case 'export':printDeck();break;
    case 'sample':replaceDeck(sample());break;
    case 'new-slide':newSlide();break;
    case 'duplicate-slide':duplicateSlide();break;
    case 'delete-slide':deleteSlide();break;
    case 'slide-up':reorder(active,active-1);break;
    case 'slide-down':reorder(active,active+1);break;
    case 'undo':history(-1);break;
    case 'redo':history(1);break;
    case 'duplicate':if(focusArea==='film'&&!selected.size)duplicateSlide();else pasteObjects(chosen());break;
    case 'delete':if(focusArea==='film'&&!selected.size)deleteSlide();else deleteObjects();break;
    case 'copy':copyObjects();break;
    case 'cut':copyObjects(true);break;
    case 'paste':pasteObjects(clip);break;
    case 'select-all':selected=new Set(slide().elements.map(e=>e.id));focusArea='canvas';render();stage.focus();break;
    case 'select':setMode('select');break;
    case 'insert-text':case 'insert-line':case 'insert-rect':case 'insert-ellipse':setMode(action.slice(7));break;
    case 'image':$('image-file').click();break;
    case 'front':case 'forward':case 'backward':case 'back':orderObjects(action);break;
    case 'bold':case 'italic':case 'underline':case 'strike':{const e=chosen().find(e=>e.kind==='text');if(e)setProp(action,!e[action]);break;}
    case 'rulers':showRulers=!showRulers;render();break;
    case 'notes':showNotes=!showNotes;render();break;
    case 'inspector':showInspector=!showInspector;render();break;
    case 'snap':snapEnabled=!snapEnabled;toast(snapEnabled?'Snap guides on':'Snap guides off');break;
    case 'background':case 'text-color':case 'fill-color':case 'stroke-color':colorMenu(b,({background:'background','text-color':'color','fill-color':'fill','stroke-color':'stroke'})[action]);break;
    case 'swatch':setProp(b.dataset.prop,b.dataset.value);break;
    case 'layouts':case 'apply-layouts':showMenu(b,layoutItems.map(([label,kind])=>[label,'layout-'+(action==='layouts'?'new':'apply')+'-'+kind]));break;
    case 'themes':showMenu(b,[['Studio','theme-studio'],['Field Paper','theme-paper'],['Deep Pine','theme-pine'],['Midnight','theme-ink']]);break;
    case 'shapes':showMenu(b,[['Rectangle','insert-rect'],['Ellipse','insert-ellipse']]);break;
    case 'arrange-options':showMenu(b,menus.Arrange);break;
    case 'align-text':showMenu(b,[['Left','text-left'],['Center','text-center'],['Right','text-right'],['Justify','text-justify']]);break;
    case 'line-spacing':showMenu(b,[['Single','leading-1.16'],['1.5','leading-1.5'],['Double','leading-2']]);break;
    case 'list-options':showMenu(b,[['Bulleted list','list-bullet'],['Numbered list','list-number'],['No list','list-none']]);break;
    case 'zoom':showMenu(b,[['Fit','zoom-fit'],...([25,50,75,100,125,150,200].map(v=>[v+'%','zoom-'+v]))]);break;
    case 'present-menu':showMenu(b,[['Present from current slide','present'],['Present from beginning','present-first']]);break;
    case 'present':startShow(active);break;
    case 'present-first':startShow(0);break;
    case 'prev-present':if(presenting!==null){presenting=Math.max(0,presenting-1);drawShow();}break;
    case 'next-present':if(presenting!==null){presenting=Math.min(doc.slides.length-1,presenting+1);drawShow();}break;
    case 'end-present':endShow();break;
    case 'about':dialog('Folios','A local-first presentation editor. Edit Field Notes, or start a new deck in File. Use Download Folios deck for a portable copy, and Export PDF to save or print slides.');break;
    case 'native-brief':{const a=node('a');a.href='Folios-Cursor-Brief.md';a.download='Folios-Cursor-Brief.md';a.click();break;}
    case 'shortcuts':{
      const list=node('dl');for(const [name,key] of [['New slide','⌘ / Ctrl + M'],['Download deck','⌘ / Ctrl + S'],['Undo / redo','⌘ / Ctrl + Z / ⇧Z'],['Duplicate selection','⌘ / Ctrl + D'],['Bold, italic, underline','⌘ / Ctrl + B, I, U'],['Search menus','Option + /'],['Nudge selected objects','Arrow keys'],['Nudge 10 units','Shift + arrow'],['Exit presentation or text editing','Escape']]){
        const dt=node('dt'),dd=node('dd');dt.textContent=name;dd.textContent=key;list.append(dt,dd);
      }dialog('Keyboard shortcuts',list);break;
    }
    case 'close-dialog':$('dialog').close();break;
    case 'search':searchCommands(b);break;
  }
}
for(const name of Object.keys(menus)){
  const b=node('button');b.textContent=name;b.dataset.menu=name;b.setAttribute('aria-haspopup','true');$('menus').append(b);
}
document.addEventListener('click',ev=>{
  const b=ev.target.closest('button');
  if(b?.dataset.menu){const reopen=popup.hidden||popup.dataset.menu!==b.dataset.menu;finishEdit();hideMenu();if(reopen){showMenu(b,menus[b.dataset.menu]);popup.dataset.menu=b.dataset.menu;}return;}
  if(b?.dataset.do){hideMenu();popup.dataset.menu='';act(b.dataset.do,b);return;}
  if(b?.dataset.slide!==undefined){hideMenu();selectSlide(Number(b.dataset.slide));return;}
  if(!popup.contains(ev.target))hideMenu();
});
document.addEventListener('change',ev=>{
  if(ev.target.matches('input[data-prop], select[data-prop]')){const {prop}=ev.target.dataset;setProp(prop,ev.target.value);if(popup.contains(ev.target))hideMenu();}
});
document.addEventListener('keydown',ev=>{
  const k=ev.key.toLowerCase(),meta=ev.metaKey||ev.ctrlKey;
  if(presenting!==null){
    if(['escape','arrowright','arrowdown','pagedown',' ','arrowleft','arrowup','pageup','home','end'].includes(k))ev.preventDefault();
    if(k==='escape')endShow();
    else if(['arrowright','arrowdown','pagedown',' '].includes(k))act('next-present');
    else if(['arrowleft','arrowup','pageup'].includes(k))act('prev-present');
    else if(k==='home'){presenting=0;drawShow();}else if(k==='end'){presenting=doc.slides.length-1;drawShow();}
    return;
  }
  if($('dialog').open)return;
  if(k==='escape'){
    if(!popup.hidden){hideMenu();stage.focus();}
    else if(editing){ev.preventDefault();finishEdit();stage.focus();}
    else{selected.clear();setMode('select');render();}
    return;
  }
  if(meta&&k==='s'){ev.preventDefault();download();return;}
  if(isForm(ev.target))return;
  if(ev.altKey&&k==='/'){ev.preventDefault();searchCommands(toolbar.firstElementChild);return;}
  const shortcuts={m:'new-slide',d:'duplicate',o:'open',p:'export',a:'select-all',z:ev.shiftKey?'redo':'undo',y:'redo',b:'bold',i:'italic',u:'underline','/':'shortcuts'};
  if(meta&&shortcuts[k]){ev.preventDefault();act(shortcuts[k]);return;}
  if(k==='delete'||k==='backspace'){ev.preventDefault();act('delete');return;}
  const delta={arrowleft:[-1,0],arrowright:[1,0],arrowup:[0,-1],arrowdown:[0,1]}[k];
  if(delta&&selected.size){ev.preventDefault();change(()=>{for(const e of chosen()){e.x=number(e.x+delta[0]*(ev.shiftKey?10:1),e.x,-W*2,W*3);e.y=number(e.y+delta[1]*(ev.shiftKey?10:1),e.y,-H*2,H*3);}});}
  else if(focusArea==='film'&&['arrowup','arrowdown','pageup','pagedown','home','end'].includes(k)){
    ev.preventDefault();selectSlide(k==='home'?0:k==='end'?doc.slides.length-1:active+(['arrowup','pageup'].includes(k)?-1:1));
  }
});
for(const event of ['copy','cut']){
  document.addEventListener(event,ev=>{
    if(isForm(ev.target)||!chosen().length||presenting!==null)return;
    ev.preventDefault();ev.clipboardData?.setData('application/x-folios-elements',JSON.stringify(chosen()));copyObjects(event==='cut');
  });
}
document.addEventListener('paste',ev=>{
  if(isForm(ev.target)||presenting!==null)return;
  const data=ev.clipboardData,raw=data?.getData('application/x-folios-elements');
  if(raw){try{const entries=normalize({version:1,slides:[{elements:JSON.parse(raw)}]}).slides[0].elements;ev.preventDefault();pasteObjects(entries);}catch{toast('Could not paste those objects');}return;}
  const file=Array.from(data?.files??[]).find(f=>f.type.startsWith('image/'));
  if(file){ev.preventDefault();addImage(file);return;}
  const value=data?.getData('text/plain');
  if(value){ev.preventDefault();pasteObjects([words(value.slice(0,20000),130,140,550,140)],0);}
  else if(clip){ev.preventDefault();pasteObjects(clip);}
});
document.addEventListener('fullscreenchange',()=>{if(presenting!==null&&!document.fullscreenElement)endShow();});
window.addEventListener('pagehide',()=>{if(editing){editing.e.text=editing.ink.innerText.slice(0,20000);}save();});
new ResizeObserver(resize).observe(stage);
for(const [id,max,step,axis] of [['ruler-h',W,128,'left'],['ruler-v',H,144,'top']]){
  for(let i=0;i<max;i+=step){const mark=node('span');mark.textContent=i/step;mark.style[axis]=(i/max*100)+'%';$(id).append(mark);}
}
$('presenter').addEventListener('click',ev=>{if(!ev.target.closest('button'))act('next-present');});
document.querySelector('[data-do="present-menu"]').innerHTML=icon('down');
canvas.addEventListener('pointerleave',()=>{if(!gesture)drawGuides([]);});
status('Saved locally');render();
if(initialNotice)toast(initialNotice);
