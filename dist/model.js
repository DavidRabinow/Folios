/* Folios document format v1. Geometry and text sizes use 1280 × 720 slide units. */
const Folios = (() => {
  const W = 1280, H = 720;
  const id = () => globalThis.crypto?.randomUUID?.() ?? Math.random().toString(36).slice(2);
  const fonts = ['Arial','Helvetica Neue','Georgia','Times New Roman','Verdana','Trebuchet MS','Courier New'];
  const clone = value => JSON.parse(JSON.stringify(value));
  const number = (value, fallback, min, max) => Number.isFinite(value) ? Math.min(max, Math.max(min, value)) : fallback;
  const color = (value, fallback) => /^#[\da-f]{6}$/i.test(value) ? value : fallback;
  const image = value => typeof value === 'string' && (/^data:image\/(?:png|jpeg|webp|gif|avif);base64,[a-z\d+/=]+$/i.test(value) || value === art) && value.length <= 10000000;
  const text = (value, fallback='', max=20000) => typeof value === 'string' ? value.slice(0,max) : fallback;
  const element = (kind, values={}) => ({
    id:id(), kind, x:100,y:100,w:300,h:160,rotate:0,fill:'#c9ddfc',stroke:'#214b94',strokeWidth:0,
    text:'',font:'Arial',size:36,bold:false,italic:false,underline:false,strike:false,leading:1.16,list:'none',color:'#202124',align:'left', src:'',
    ...values
  });
  const line = values => element('line',{h:8,stroke:'#202124',strokeWidth:3,...values});
  const words = (value,x,y,w,h,options={}) => element('text',{text:value,x,y,w,h,...options});
  const slide = (background='#ffffff',elements=[],notes='') => ({id:id(), background,elements,notes});
  function layout(name) {
    if (name === 'title') return slide('#ffffff',[words('Click to edit title',115,248,1050,100,{size:70,align:'center'}),words('Click to edit subtitle',150,360,980,85,{size:35,align:'center',color:'#566474'})]);
    if (name === 'body') return slide('#ffffff',[words('Click to edit title',72,62,1136,95,{size:62}),words('Click to edit body text',75,199,1130,423,{size:36})]);
    if (name === 'two') return slide('#ffffff',[words('Click to edit title',72,62,1136,95,{size:62}),words('Click to edit left column',75,199,530,423,{size:34}),words('Click to edit right column',675,199,530,423,{size:34})]);
    return slide();
  }
  const artwork = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 680"><rect width="640" height="680" fill="#193f32"/><path fill="#244b39" d="M0 0h640v680H0z"/><circle cx="434" cy="203" r="108" fill="#d8e894"/><path d="M0 397 143 233 259 348 318 302 434 407 541 271 640 365v315H0z" fill="#517b57"/><path d="M0 433 116 330 206 406 322 363 430 474 567 353 640 399v281H0z" fill="#395f47"/><path d="M0 493c114-63 221-70 340-26 121 45 211 32 300-7v220H0z" fill="#294e3c"/><path d="M0 573c120-48 239-51 370-6 101 35 194 12 270-22v135H0z" fill="#163d32"/><g fill="none" stroke="#96af7d" opacity=".62"><path d="M-12 469c130-68 245-70 378-22s216 29 284-6M-12 484c130-68 245-70 378-22s216 29 284-6M-12 499c130-68 245-70 378-22s216 29 284-6M-12 514c130-68 245-70 378-22s216 29 284-6M-12 529c130-68 245-70 378-22s216 29 284-6M-12 544c130-68 245-70 378-22s216 29 284-6M-12 559c130-68 245-70 378-22s216 29 284-6M-12 574c130-68 245-70 378-22s216 29 284-6M-12 589c130-68 245-70 378-22s216 29 284-6"/></g><path d="M24 65V25h40m552 40V25h-40M24 615v40h40m552-40v40h-40" stroke="#e6eed0" fill="none" stroke-width="2"/><circle cx="434" cy="203" r="126" fill="none" stroke="#d8e894" stroke-dasharray="2 8"/><path d="M434 65v15m0 247v15M296 203h15m247 0h15" stroke="#d8e894" stroke-width="2"/></svg>';
  const art = 'data:image/svg+xml,' + encodeURIComponent(artwork);
  function sample() {
    const ink='#223b32', secondary='#506052', lime='#e0edaa', cream='#f5f1e3', pine='#183f34';
    const tag = (value,x=65,y=65,col=pine) => words(value,x,y,520,38,{size:21,bold:true,color:col});
    const foot = (value,col=secondary) => words(value,65,647,540,30,{size:17,bold:true,color:col});
    const rule = (y,col='#a9b1a2',w=546) => line({x:65,y,w,h:3,stroke:col,strokeWidth:2});
    return {version:1,title:'Field Notes',slides:[
      slide(cream,[element('image',{src:art,x:643,y:0,w:677.65,h:720}),tag('F I E L D W O R K   /   0 1'),rule(118),words('Field\nNotes',62,195,575,245,{font:'Georgia',size:116,color:ink}),words('A closer look at the places\nwe pass every day.',68,487,540,100,{size:31,color:secondary}),rule(625),foot('AN OBSERVATION PROJECT')],'Introduce the project. Start with a place everyone in the room knows.'),
      slide(pine,[element('image',{src:art,x:0,y:-266,w:1280,h:1360}),element('rect',{x:63,y:458,w:600,h:197,fill:pine}),words('The familiar,\nseen again.',85,480,560,150,{font:'Georgia',size:62,color:cream}),tag('0 2   /   O B S E R V E',65,61,cream)],'Give the room a moment to look before speaking.'),
      slide(lime,[tag('0 3   /   T H E   M E T H O D'),words('15',58,149,740,401,{font:'Georgia',size:330,color:pine}),words('minutes',765,306,445,100,{font:'Georgia',size:78,color:pine}),words('in one place, with enough time\nto notice what changes.',770,430,465,120,{size:31,color:pine}),rule(622,pine,1150),foot('ONE PLACE. ONE NOTEBOOK.',pine)],'Explain why we chose a 15-minute observation window.'),
      slide(cream,[tag('0 4   /   W H A T   T O   N O T E'),words('Read the landscape.',64,143,1150,115,{font:'Georgia',size:77,color:ink}),rule(282,'#a9b1a2',1150),words('01 / Patterns',65,329,520,68,{font:'Georgia',size:51,color:ink}),words('Where do people stop?\nWhich paths repeat?\nWhat changes over time?',66,420,520,170,{size:34,color:secondary}),words('02 / Details',670,329,520,68,{font:'Georgia',size:51,color:ink}),words('Record a sound, a color,\nor a small thing you would\nusually walk past.',671,420,520,170,{size:34,color:secondary}),rule(625,'#a9b1a2',1150),foot('THE OBSERVATION SHEET')],'Use one example for each column.'),
      slide(pine,[tag('0 5   /   Y O U R   T U R N',65,65,lime),rule(120,'#82a78e',1150),words('What did\nyou notice?',60,180,1100,325,{font:'Georgia',size:135,color:cream}),rule(610,'#82a78e',1150),foot('FIELD NOTES  /  END',lime),element('ellipse',{x:1100,y:544,w:102,h:102,fill:lime})],'Invite everyone to share one detail.'),
    ]};
  }
  function normalize(doc) {
    if (!doc || doc.version !== 1 || !Array.isArray(doc.slides) || !doc.slides.length || doc.slides.length > 200) throw Error('This is not a supported Folios deck.');
    return {version:1,title:text(doc.title,'Untitled presentation',110),slides:doc.slides.map(s => {
      if (!s || !Array.isArray(s.elements) || s.elements.length>500) throw Error('This deck contains an invalid slide.');
      return slide(color(s.background,'#ffffff'),s.elements.map(e => {
        if (!e || !['text','image','rect','ellipse','line'].includes(e.kind)) throw Error('This deck contains an unsupported object.');
        if(e.kind === 'image' && !image(e.src)) throw Error('This deck contains an unsupported image.');
        return element(e.kind,{
          x:number(e.x,0,-W*2,W*3),y:number(e.y,0,-H*2,H*3),w:number(e.w,300,1,W*4),h:number(e.h,150,1,H*4),
          rotate:number(e.rotate,0,-360,360),fill:color(e.fill,'#c9ddfc'),stroke:color(e.stroke,'#214b94'),
          strokeWidth:number(e.strokeWidth,0,0,20),text:text(e.text),font:fonts.includes(e.font)?e.font:'Arial',
          size:number(e.size,36,6,400),bold:e.bold===true,italic:e.italic===true,underline:e.underline===true,strike:e.strike===true,leading:number(e.leading,1.16,0.8,3),list:['bullet','number'].includes(e.list)?e.list:'none',
          color:color(e.color,'#202124'),align:['left','center','right','justify'].includes(e.align)?e.align:'left',src:e.kind==='image'?e.src:''
        });
      }),text(s.notes));
    })};
  }
  return {W,H,id,fonts,clone,number,color,element,line,words,layout,sample,normalize,image};
})();
if (typeof module !== 'undefined') module.exports = Folios;
