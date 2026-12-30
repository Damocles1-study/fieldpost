// A copy is interchangeable with the Swift application. Timestamps use Apple's 2001 epoch.
// The printed date is a separate calendar label, never an instant in another time zone.
const appleEpoch=978307200
const now=()=>Date.now()/1000-appleEpoch
const calendarInt=d=>d.getFullYear()*10000+(d.getMonth()+1)*100+d.getDate()
const dayString=n=>{const v=String(n).padStart(8,'0');return v.slice(0,4)+'-'+v.slice(4,6)+'-'+v.slice(6)}
const dayDate=n=>new Date(dayString(n)+'T12:00:00')
const validDay=value=>{
  if(!Number.isInteger(value)||value<10101||value>99991231)return false
  const d=new Date(dayString(value)+'T12:00:00Z')
  return Number.isFinite(+d) && d.toISOString().slice(0,10)===dayString(value)
}
const month='January February March April May June July August September October November December'.split(' ')
function dateLine(l){
  if(!l.dated)return ''
  const y=Math.floor(l.paperDay/10000),m=Math.floor(l.paperDay/100)%100,d=l.paperDay%100
  return l.lang?d+' '+month[m-1]+' '+y:y+' 年 '+m+' 月 '+d+' 日'
}
function uuid(){
  if(crypto.randomUUID)return crypto.randomUUID().toUpperCase()
  const a=crypto.getRandomValues(new Uint8Array(16))
  a[6]=(a[6]&15)|64
  a[8]=(a[8]&63)|128
  return Array.from(a,(v,i)=>([4,6,8,10].includes(i)?'-':'')+v.toString(16).padStart(2,'0')).join('').toUpperCase()
}
const identity=/^[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}$/i
const blankPocket=()=>({version:1,locale:0,page:0,skin:'automatic',marks:[],clippings:{},letters:[],largerLabels:false})
const capacity=32*1024*1024
const pocketKey='studio.borrowedlight.Fieldpost.v1'
// Never spread imported objects into state. Recreate the known fields and ignore extras.
function takePocket(raw){
  if(typeof raw!=='string'||raw.length>capacity||encodeText(raw).length>capacity)throw Error('capacity')
  const src=JSON.parse(raw),answer=blankPocket()
  function require(ok){if(!ok)throw Error('unreadable pocket')}
  const record=v=>v!==null&&typeof v==='object'&&!Array.isArray(v)
  const bounded=(v,a=0,b=1)=>Number.isFinite(v)&&v>=a&&v<=b
  const soundText=s=>typeof s==='string'&&!/[\uD800-\uDFFF]/u.test(s)
  const point=p=>record(p)&&bounded(p.x)&&bounded(p.y)
  const stamp=p=>{
    require(point(p)&&bounded(p.side,.03,1.001)&&Array.isArray(p.label)&&p.label.length===2&&
      p.label.every(v=>soundText(v)&&encodeText(v).length<=300))
    return {x:p.x,y:p.y,side:p.side,label:p.label}
  }
  const choice=(schema,value)=>typeof value==='string'&&Object.hasOwn(schema,value)
  require(record(src)&&src.version===1&&[0,1].includes(src.locale)&&Number.isInteger(src.page)&&src.page>=0&&src.page<scenes.length)
  require(choice(skinNames,src.skin)&&typeof src.largerLabels==='boolean')
  require(Array.isArray(src.letters)&&Array.isArray(src.marks)&&src.marks.every(v=>catalogue.has(v))&&record(src.clippings))
  answer.locale=src.locale
  answer.skin=src.skin
  answer.page=src.page
  answer.largerLabels=src.largerLabels
  answer.marks=Array.from(new Set(src.marks))
  for(const k of Object.keys(src.clippings)){
    require(catalogue.has(k))
    answer.clippings[k]=stamp(src.clippings[k])
  }
  const seen=new Set()
  for(const item of src.letters){
    require(record(item)&&typeof item.id==='string'&&identity.test(item.id))
    const id=item.id.toUpperCase()
    const {painting,lang,to,message,from,posted,dated,format,stock:paper,script,fitted,focus,modified}=item
    require(!seen.has(id)&&catalogue.has(painting)&&[0,1].includes(lang))
    seen.add(id)
    require([to,message,from].every(soundText)&&typeof dated==='boolean'&&typeof fitted==='boolean')
    require([posted,modified].every(v=>bounded(v,-62135596800-appleEpoch,253402300799-appleEpoch)))
    require(choice(formatNames,format)&&choice(stock,paper)&&choice(faces,script))
    const paperDay=item.paperDay??calendarInt(new Date((posted+appleEpoch)*1000))
    require(validDay(paperDay))
    const l={id,painting,lang,piece:stamp(item.piece),to,message,from,posted,paperDay,dated,format,stock:paper,script,fitted,modified}
    if(focus!=null){
      require(point(focus)&&bounded(focus.zoom,1,4))
      l.focus={x:focus.x,y:focus.y,zoom:focus.zoom}
    }
    answer.letters.push(l)
  }
  return answer
}
const pocketBytes=p=>{
  const text=JSON.stringify(p)
  if(text.length>capacity||encodeText(text).length>capacity)throw Error('capacity')
  return text
}
const comparable=l=>JSON.stringify([l.painting,l.lang,l.piece.x,l.piece.y,l.piece.side,l.piece.label,l.to,l.message,
    l.from,l.paperDay,l.dated,l.format,l.stock,l.script,l.fitted,l.focus?[l.focus.x,l.focus.y,l.focus.zoom]:null])
function combine(mine,batch){
  const local=new Map(mine.letters.map(l=>[l.id,l])),extras=[]
  const known=new Set(mine.letters.map(comparable))
  for(const l of batch.letters){
    if(!local.has(l.id))extras.push(l)
    else if(!known.has(comparable(l)))extras.push({...l,id:uuid()})
  }
  return {...mine,marks:Array.from(new Set([...mine.marks,...batch.marks])),
    clippings:{...batch.clippings,...mine.clippings},letters:extras.concat(mine.letters)}
}
let diskBefore=null,problem='',pendingStore=false,storageTimer=0,handledProblem='',redrawOnClose=false
function openPocket(){
  try{
    diskBefore=localStorage.getItem(pocketKey)
    if(diskBefore!==null){
      try{return takePocket(diskBefore)}catch{problem='damaged'}
    }
  }catch{problem='private'}
  return blankPocket()
}
let pocket=openPocket(),removed=null
function failureText(){
  if(problem==='damaged')return t('原信匣无法读取，已保留原件。请另存备份。','The original file is safe but unreadable. Back up new work separately.')
  if(problem==='moved')return t('另一页改过信匣。请先备份，刷新后合并。','Another tab changed Letters. Back up here, reload, then merge.')
  if(problem==='private')return t('当前浏览器没有开放储存。关闭前请备份。','This browser blocks local storage. Back up before closing.')
  if(problem==='capacity')return t('文件超过 32 MiB。原件仍留在本机。','The file exceeds 32 MiB. Your previous copy is safe.')
  return t('尚未存到本机。关闭前请先备份。','Changes have not been saved. Back up before closing.')
}
function reportStorage(){
  const area=$('#disk-state')
  if(area){
    area.classList.toggle('failed',!!problem)
    area.hidden=!problem
    area.innerHTML=problem?`${ih('warn')}<span>${h(failureText())}</span>${button('backup',t('备份','Back up'),'','text-button')}`:''
  }
  const keep=$('#stored-line')
  if(keep)keep.textContent=problem?'':pendingStore?t('正在保存…','Saving…'):t('已在信匣','In Letters')
  if(problem&&handledProblem!==problem){
    handledProblem=problem
    if(typeof notice==='function')notice(failureText(),'warn')
  }
}
function storeNow(){
  clearTimeout(storageTimer)
  if(!pendingStore)return !problem
  try{
    if(['damaged','moved','private'].includes(problem))return false
    const packet=pocketBytes(pocket)
    if((localStorage.getItem(pocketKey)??null)!==diskBefore){
      problem='moved'
      return false
    }
    localStorage.setItem(pocketKey,packet)
    diskBefore=packet
    pendingStore=false
    handledProblem=problem=''
    return true
  }catch(e){
    problem=e.message==='capacity'?'capacity':'quota'
    return false
  }finally{reportStorage()}
}
function scheduleSave(immediate=false){
  pendingStore=true
  clearTimeout(storageTimer)
  if(immediate)return storeNow()
  storageTimer=setTimeout(storeNow,240)
}
window.addEventListener('pagehide',storeNow)
document.addEventListener('visibilitychange',()=>{if(document.hidden)storeNow()})
// Storage events may arrive late or out of order in a background tab.
// Read the current bytes again at each decision, including after history restoration.
function syncPocket(){
  if(problem==='private'||problem==='damaged'||problem==='moved')return
  let raw
  try{raw=localStorage.getItem(pocketKey)}catch{problem='private';reportStorage();return}
  if(raw===diskBefore)return
  if(raw===null||problem||pendingStore||route.kind==='compose'||route.kind==='cut'){
    problem='moved'
    reportStorage()
    if(leaf.open&&(chosenLetter||incoming))cancelOldChoice(failureText())
    return
  }
  let fresh
  try{fresh=takePocket(raw)}catch{
    problem='damaged'
    reportStorage()
    if(leaf.open&&(chosenLetter||incoming))cancelOldChoice(failureText())
    return
  }
  pocket=fresh
  diskBefore=raw
  removed=null
  if(!leaf.open){resizeSheet();return}
  redrawOnClose=true
  if(chosenLetter){
    const current=lookupLetter(chosenLetter.id)
    if(!sameIssue(chosenLetter,current))cancelOldChoice(changedMessage(current))
  }else if(incoming||backupPacket!==null)cancelOldChoice(otherLettersChanged())
}
window.addEventListener('storage',e=>{
  if(e.key===pocketKey||e.key===null)syncPocket()
})
window.addEventListener('pageshow',e=>{if(e.persisted)syncPocket()})
function newCard(a,piece=zoomOf(a)){
  const stamp=now()
  return {id:uuid(),painting:a.id,lang:pocket.locale,piece,to:'',message:seed(a,pocket.locale),from:'',
    posted:stamp,paperDay:calendarInt(new Date()),dated:true,format:'letter',stock:'rice',script:'book',fitted:false,modified:stamp}
}
function changeCaption(l,next){
  const a=catalogue.get(l.painting)
  if(l.message===seed(a,l.lang))l.message=seed(a,next)
  l.lang=next
  if(next===1&&l.script==='columns'&&!hasHan(l.to+l.message+l.from))l.script='book'
}
function recorded(l){return pocket.letters.some(q=>q.id===l.id)}
function saveCard(l,immediately=false){
  l.modified=now()
  const copy={...l,piece:{...l.piece}}
  if(l.focus)copy.focus={...l.focus}
  pocket.letters=[copy,...pocket.letters.filter(note=>note.id!==l.id)]
  return scheduleSave(immediately)
}
function mark(a){
  if(saved(a))pocket.marks=pocket.marks.filter(k=>k!==a.id)
  else pocket.marks.push(a.id)
  scheduleSave()
}
function undoRemove(){
  if(!removed)return
  let {note,i}=removed
  const old=pocket.letters.find(l=>l.id===note.id)
  if(old&&comparable(note)!==comparable(old))note={...note,id:uuid()}
  if(!old||note.id!==old.id)pocket.letters.splice(Math.min(i,pocket.letters.length),0,note)
  removed=null
  scheduleSave(true)
  if(leaf.open)leaf.close()
  clearNotice()
  draw(false)
}
