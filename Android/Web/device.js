// Additional Android support. One local document, one destination at a time.
if(!window.structuredClone)window.structuredClone=v=>JSON.parse(JSON.stringify(v))
if(!Object.hasOwn)Object.hasOwn=(v,k)=>Object.prototype.hasOwnProperty.call(v,k)
if(!Array.prototype.at)Object.defineProperty(Array.prototype,'at',{value:function(n){return this[n<0?this.length+n:n]}})
if(!String.prototype.replaceAll)Object.defineProperty(String.prototype,'replaceAll',{value:function(a,b){return String(this).split(a).join(b)}})

if(!Element.prototype.replaceChildren)Object.defineProperty(Element.prototype,'replaceChildren',{value:function(...nodes){this.textContent='';this.append(...nodes)}})
if(!CSS.supports('aspect-ratio:1')){
  const probe=document.createElement('div')
  probe.style.cssText='display:flex;flex-direction:column;row-gap:1px;position:absolute;visibility:hidden'
  probe.append(document.createElement('i'),document.createElement('i'))
  document.body.append(probe)
  if(probe.offsetHeight!==1)document.body.classList.add('old-space')
  probe.remove()
}
let courier=null,parcel=null
function tint(){
  const tint=document.querySelector('meta[name=theme-color]').content
  if(courier)courier.postMessage('paper:'+tint)
}
function deliver(issue,state){
  if(!parcel||parcel!==issue)return
  parcel=null
  if(state==='failed')issue.reject(Error('storage'))
  else issue.resolve(state==='done')
}
async function sendMore(issue){
  try{
    const start=issue.start
    const bytes=new Uint8Array(await issue.blob.slice(start,start+196608).arrayBuffer())
    if(issue!==parcel)return
    const text=[]
    for(let i=0;i<bytes.length;i+=8192)text.push(String.fromCharCode(...bytes.subarray(i,i+8192)))
    issue.start+=bytes.length
    courier.postMessage(issue.id+':data:'+btoa(text.join('')))
  }catch{
    courier.postMessage(issue.id+':abort')
    deliver(issue,'failed')
  }
}
function onDelivery(event){
  if(event.data==='appearance:night'||event.data==='appearance:light'){
    const value=event.data==='appearance:night'
    if(window.fieldpostNight!==value){
      window.fieldpostNight=value
      if(pocket.skin==='automatic')updateLook()
    }
    return
  }
  const issue=parcel
  if(!issue||typeof event.data!=='string')return
  const [id,state]=event.data.split(':')
  if(issue.id!==id)return
  if(state==='ack')sendMore(issue)
  else deliver(issue,state)
}
function receivePort(e){
  if(!window.deskReady||courier||e.data!=='FIELDPOST_1'||e.ports.length!==1||location.origin!=='https://appassets.androidplatform.net')return
  courier=e.ports[0]
  courier.onmessage=onDelivery
  courier.postMessage('loaded')
  tint()
  window.removeEventListener('message',receivePort)
}
window.addEventListener('message',receivePort)
async function downloadFile(blob,name){
  if(parcel||!courier)throw Error('storage')
  const id=uuid().replace(/-/g,'')
  return new Promise((resolve,reject)=>{
    parcel={id,blob,start:0,resolve,reject}
    try{courier.postMessage(id+':start:'+blob.size+':'+name)}
    catch{deliver(parcel,'failed')}
  })
}

window.fieldpostStore=()=>{storeNow();return true}
window.fieldpostBack=()=>{
  if(leaf.open){leaf.close();return true}
  const active=document.activeElement
  if(active&&active.matches('input[type=search]')&&isMobile()){
    active.blur()
    const quit=$('[data-do="dismiss-search"]')
    if(quit){quit.click();return true}
  }
  if(route.prev){back();return true}
  if(route.kind!=='home'){goTab('home');return true}
  storeNow()
  return false
}

// An IME can change an 800 × 1200 portrait to 800 × 700 without rotating.
// Keep the actual focused input, including any unfinished composition.
function resized(){
  if(!leaf.open&&route.kind==='compose'){
    const title=$('.editorial-bar .feature-title')
    const full=pick(activeArt().name)
    if(title)title.textContent=isMobile()&&full.length>(en()?12:6)?t('画笺','Card'):full
    return
  }
  if(!leaf.open&&document.activeElement?.matches('input[type=search]')){
    const tool=$('.search-tool')
    if(tool)tool.outerHTML=searchTool()
    return
  }
  resizeSheet()
}
let fieldTimer=0
function exposeInput(){
  clearTimeout(fieldTimer)
  fieldTimer=setTimeout(()=>{
    const field=document.activeElement
    if(!field?.matches('#card-message,#card-from,#card-to,input[type=search]'))return
    const r=field.getBoundingClientRect(),parent=field.closest('.inspector,[data-scroll]')
    if(!parent||r.height<1)return
    const viewport=parent.getBoundingClientRect()
    const bottom=Math.min(innerHeight,viewport.bottom)-6,top=Math.max(0,viewport.top)+6
    if(r.bottom>bottom||r.top<top)field.scrollIntoView({block:'nearest',inline:'nearest'})
  },115)
}
addEventListener('resize',exposeInput)
document.addEventListener('focusin',exposeInput)
