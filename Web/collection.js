// Rectangles use coordinates of the untrimmed museum photograph.
// Values in a portable stamp always refer to that image, in either edition.
const $=(q,scope=document)=>scope.querySelector(q)
const $$=(q,scope=document)=>Array.from(scope.querySelectorAll(q))
const app=$('#folio'),leaf=$('#leaf'),live=$('#reader')
const root=document.documentElement
const atlas=JSON.parse($('#catalogue').textContent)
const {works,scenes}=atlas
const catalogue=new Map(works.map(a=>[a.id,a]))
const pageOf=a=>scenes[Math.floor((a.number-1)/2)]
const nth=n=>works[n-1]
const mate=a=>works[(a.number-1)^1]
const left=scene=>catalogue.get(scene.first)
const right=scene=>catalogue.get(scene.second)
const clamp=(n,lo,hi)=>Math.min(hi,Math.max(lo,n))
const n2=n=>String(n).padStart(2,'0')
const mod=(n,l)=>(n%l+l)%l
const h=t=>String(t??'').replace(/[&<>"']/g,k=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[k]))
const textLines=s=>h(s).replaceAll('\n','<br>')
const runOn=(q,lang)=>q.heading[lang].replace('\n',lang?' ':'')
const byline=(a,l)=>a.artist[l]+(l?', ':'　')+a.date[l].replaceAll(' ','\u00a0')
const custom=['自取','Custom']
const stock={
  rice:['FAF6E9','232820','A5361F','585447','米白','Ivory'],
  sage:['E3E9D9','223D31','9B431A','465645','豆青','Celadon'],
  pink:['F6E4DC','4C2823','992B24','694C45','浅绯','Blush'],
  blue:['DBE7E9','192F44','244A7A','3D5263','天青','Mist'],
  night:['172F35','F7EAD0','F3BB7E','BFCFCC','松烟','Pine ink']
}
const formatNames={letter:['横笺','Letter'],portrait:['竖笺','Portrait'],postcard:['双面','Two sides']}
const faces={book:['宋体','Roman'],brush:['楷体','Italic'],columns:['竖排','Vertical']}
const skinNames={automatic:['跟随系统','System'],light:['日间','Light'],dark:['夜间','Dark']}
const encodeText=t=>new TextEncoder().encode(t)
const roundBox=(x,y,w,h)=>({x,y,w,h})
const photo=a=>roundBox(0,0,a.width,a.height)
const aspect=r=>r.w/r.h
const ratio=a=>aspect(a.recto)
const union=(a,b)=>roundBox(Math.min(a.x,b.x),Math.min(a.y,b.y),
    Math.max(a.x+a.w,b.x+b.w)-Math.min(a.x,b.x),Math.max(a.y+a.h,b.y+b.h)-Math.min(a.y,b.y))
function contained(r,w,h) {
  const f=Math.min(w/r.w,h/r.h),sw=r.w*f,sh=r.h*f
  return roundBox((w-sw)/2,(h-sh)/2,sw,sh)
}
function cropped(r,proportion,x=.5,y=.5) {
  const w=Math.min(r.w,r.h*proportion),height=w/proportion
  return roundBox(r.x+(r.w-w)*x,r.y+(r.h-height)*y,w,height)
}
// A phone window is cut by hand again. Leave the mountain, the left iris, and the birds in view.
const phoneAnchors={4:[.54,.29],6:[.125,.54],7:[.8,.44],8:[.48,.36],9:[.373,.17],
  11:[.897,.5],13:[.972,.28],14:[.713,.56],16:[.687,.36],19:[.607,.7],24:[.701,.7]}
function sceneWindow(s,r) {
  const a=left(s),c=s.crop,[x,y]=isMobile()&&phoneAnchors[s.number]||c.slice(4)
  return cropped(roundBox(c[0]*a.width,c[1]*a.height,c[2]*a.width,c[3]*a.height),r,x,y)
}
function cutSquare(a,m){
  const u=Math.min(a.width,a.height)*clamp(m.side,.06,1)
  return roundBox(clamp(m.x*a.width-u/2,0,a.width-u),clamp(m.y*a.height-u/2,0,a.height-u),u,u)
}
function setCut(a,x,y,side) {
  const z=a.zone,d=Math.min(z.w,z.h)*clamp(side,.075,1)
  const cx=clamp(x,z.x+d/2,z.x+z.w-d/2),cy=clamp(y,z.y+d/2,z.y+z.h-d/2)
  return {x:cx/a.width,y:cy/a.height,side:clamp(d/Math.min(a.width,a.height),.03,1),label:custom}
}
const localSize=(a,m)=>m.side*Math.min(a.width,a.height)/Math.min(a.zone.w,a.zone.h)
const aliases={'文森特·梵高':'凡高梵谷梵髙','克劳德·莫奈':'莫內莫内','石涛':'石濤','赵孟頫':'趙孟頫','倪瓒':'倪瓚'}
const clean=v=>v.normalize('NFKD').toLowerCase().replace(/[\s\p{P}\p{M}]/gu,'')
const tokens=text=>text.split(/\s+/).map(clean).filter(Boolean)
const matches=(index,tokens)=>tokens.every(w=>index.includes(w))
const groups=Array.from(new Map(scenes.map(s=>[s.group[0],s.group])).values())
for (const a of works){
  const [l,t,r,b]=a.margin
  a.recto=roundBox(l*a.width,t*a.height,(1-l-r)*a.width,(1-t-b)*a.height)
  a.zone=a.details.reduce((area,m)=>union(area,cutSquare(a,m)),a.recto)
  const p=pageOf(a)
  a.search=clean([a.id,a.year,a.title,...a.name,...a.artist,...a.museum,...a.date,a.numberInCollection,
      ...p.group,...p.heading,aliases[a.artist[0]]||''].join(' '))+' '+n2(a.number)
}
// Every byte comes from the page itself. Decode on first use, keep a small URL and discard the original text node.
const binaryURLs=new Map()
function medium(a,small=false){
  const key=(small?'p-':'a-')+a.id
  if (binaryURLs.has(key))return binaryURLs.get(key)
  const block=document.getElementById(key)
  if (!block)throw new Error('Missing image '+key)
  const encoded=block.textContent
  let bytes
  if(typeof Uint8Array.fromBase64==='function')bytes=Uint8Array.fromBase64(encoded)
  else{
    const source=atob(encoded)
    bytes=new Uint8Array(source.length)
    for(let i=0;i<bytes.length;i++)bytes[i]=source.charCodeAt(i)
  }
  const url=URL.createObjectURL(new Blob([bytes],{type:'image/webp'}))
  binaryURLs.set(key,url)
  block.remove()
  return url
}
const imageSet=new Map()
function loaded(a,small=false) {
  const key=(small?'p':'a')+a.id
  let value=imageSet.get(key)
  if(value)imageSet.delete(key)
  else {
    const im=new Image()
    im.src=medium(a,small)
    value=im.decode().then(()=>im).catch(err=>{imageSet.delete(key);throw err})
  }
  imageSet.set(key,value)
  const keys=Array.from(imageSet.keys()).filter(k=>k[0]===key[0])
  while (keys.length>(small?26:4))imageSet.delete(keys.shift())
  return value
}
const noMotion=matchMedia('(prefers-reduced-motion: reduce)')
const systemNight=matchMedia('(prefers-color-scheme: dark)')
const touchScreen=matchMedia('(pointer: coarse)')
const mobileMedia=matchMedia('(max-width: 719px), (max-aspect-ratio: 9/10) and (max-width: 1049px)')
const isMobile=()=>mobileMedia.matches
const night=()=>pocket.skin==='automatic'?systemNight.matches:pocket.skin==='dark'
const en=()=>pocket.locale===1
const t=(z,e)=>en()?e:z
const pick=v=>v[pocket.locale]
const sceneTitle=s=>runOn(s,pocket.locale)
const currentScene=()=>scenes[pocket.page]
const zoomOf=a=>pocket.clippings[a.id]||a.details[0]
const saved=a=>pocket.marks.includes(a.id)
function searchArt(){
  const keys=tokens(wall.query)
  return works.filter(a=>(!wall.group||wall.group===pageOf(a).group[0])&&(!wall.saved||saved(a))&&matches(a.search,keys))
}
function searchLetters(){
  const keys=tokens(tray.query)
  if(!keys.length)return pocket.letters
  return pocket.letters.filter(l=>matches(catalogue.get(l.painting).search+' '+clean([l.to,l.message,l.from,dateLine(l)].join(' ')),keys))
}
function subject(l){
  return (l.to.trim()||l.message.trim().split(/\r?\n/)[0]||catalogue.get(l.painting).name[l.lang]).slice(0,200)
}
function seed(a,l){return pageOf(a).folio[(a.number-1)%2][l]}
function definition(line,extra=''){return 'aria-label="'+h(line)+'"'+(extra?' title="'+h(extra)+'"':'')}
const highContrast=matchMedia('(prefers-contrast: more)')
const areaNow=()=>app.getBoundingClientRect()
const noScroll=(el)=>el?.focus({preventScroll:true})
const raf=()=>new Promise(resolve=>requestAnimationFrame(resolve))
