// A negative semicircle at each pitch is the same die in the editor, the PNG and the PDF.
function ticketEdge(w=200,h=235){
  const d=['M0 0'],r=.32*Math.min(w/14,h/17),c=.552285*r
  const pair=(a,b)=>Number(a.toFixed(4))+' '+Number(b.toFixed(4))
  function perfs(x,y,dx,dy,step,n){
    const at=(len,off=0)=>pair(x+dx*len-dy*off,y+dy*len+dx*off)
    for(let i=0;i<n;i++){
      const a=(i+.5)*step
      d.push('L'+at(a-r),'C'+at(a-r,c),at(a-c,r),at(a,r),'C'+at(a+c,r),at(a+r,c),at(a+r))
    }
    d.push('L'+at(step*n))
  }
  perfs(0,0,1,0,w/14,14);perfs(w,0,0,1,h/17,17)
  perfs(w,h,-1,0,w/14,14);perfs(0,h,0,-1,h/17,17)
  return d.join(' ')+'Z'
}
const cutEdge=ticketEdge()
function ticket(a,detail=zoomOf(a),small=false) {
  const r=cutSquare(a,detail)
  return `<svg class="ticket" viewBox="0 0 200 235" aria-hidden="true" focusable="false">
  <path d="${cutEdge}" fill="#FFFDF4"/>
  <svg x="19.4" y="19.2" width="161.2" height="161.2" viewBox="${r.x} ${r.y} ${r.w} ${r.h}" preserveAspectRatio="none" overflow="hidden">
    <image href="${medium(a,small)}" width="${a.width}" height="${a.height}" preserveAspectRatio="none"/></svg>
  <g fill="#232B25"><text x="19.4" y="207.6" font-size="15.8" letter-spacing="1.4">FIELDPOST</text>
    <text x="153" y="207.6" font-size="11.6" text-anchor="end" font-style="italic">No.</text>
    <text x="181" y="207.6" font-size="23.2" text-anchor="end">${n2(a.number)}</text></g></svg>`
}
function cancellation(a){
  const y=a.year,short=isMobile()&&(route.kind==='home'||(route.kind==='cut'&&ratio(a)<1.87))
  const d=[-16,-5.3,5.4,16.1].map(t=>`M${short?-163:-210} ${t}c15.5-14 31.5 14 47 0s31.5 14 47 0${short?'':' 31.5 14 47 0'}`)
  return `<svg class="strike" aria-hidden="true" viewBox="-212 -71 284 142">
    <g fill="none" stroke="currentColor">
    <path stroke-width="1.62" d="${d.join(' ')}"/>
    <circle r="69" stroke-width="1.65"/><circle r="63" stroke-width=".92"/>
    <path d="M-58 -24h116M-58 24h116" stroke-width="1.38"/></g>
    <g text-anchor="middle" fill="currentColor">
    <text x="1" y="-34" class="strike-cn" font-size="17.6" letter-spacing="3">寄 景</text>
    <text y="10" font-size="${y.length<=5?31:y.length<8?25:20.5}" letter-spacing=".45">${h(y)}</text>
    <text x="1" y="45" font-size="11.7" letter-spacing="1">FIELDPOST</text>
    </g></svg>`
}
function stamp(a,m=zoomOf(a),small=false){
  return `<span class="postage">${ticket(a,m,small)}${cancellation(a)}</span>`
}
function positionImage(a,rect) {
  return `width:${100*a.width/rect.w}%;height:${100*a.height/rect.h}%;left:${-100*rect.x/rect.w}%;top:${-100*rect.y/rect.h}%`
}
function fragment(a,r=a.recto,small=false,description='',lazy=false) {
  return `<img draggable="false" src="${medium(a,small)}" alt="${h(description)}" ${lazy?'loading="lazy" decoding="async"':''} style="${positionImage(a,r)}">`
}
function plate(a,r=a.recto,small=false,extra='',description='',lazy=false) {
  return `<span class="painting ${extra}" style="aspect-ratio:${r.w}/${r.h};--image-h:${100*r.h/r.w}%;--image-w:${r.w/r.h}">${fragment(a,r,small,description,lazy)}</span>`
}
function brand(){
  return `<button class="brand" data-do="home" ${definition(t('寄景，回到漫游','Fieldpost, back to Wander'))}>
    ${bird()}${en()?'<span class="en-name">Fieldpost</span>':'<span class="zh-name">寄景</span><em>Fieldpost</em>'}</button>`
}
function language(){return button('language',t('English','中文'),'','language',definition(t('Switch to English','切换到中文'))+' lang="'+t('en','zh-Hans')+'"')}
function arrows(what='page'){
  const prev=what==='pair'?t('上一对','Previous pair'):what==='work'?t('上一幅','Previous painting'):t('上一页','Previous')
  const next=what==='pair'?t('下一对','Next pair'):what==='work'?t('下一幅','Next painting'):t('下一页','Next')
  return `<div class="arrows">${iconBtn('prev',prev,'left')}${iconBtn('next',next,'right')}</div>`
}
function heading(title,number=''){
  return `<h1 class="section-title" tabindex="-1">${h(title)}${number===''?'':'<sup>'+number+'</sup>'}</h1>`
}
const primaryTabs=[['home','漫游','Wander','wander'],['gallery','画集','Collection','gallery'],['mail','信匣','Letters','mail']]
function navigation(){
  return `<nav class="tabs" aria-label="${t('主导航','Main navigation')}">${primaryTabs.map(([k,z,e,icon])=>`<button data-do="${k}" ${route.kind===k?'aria-current="page"':''}>${ih(icon)}<span>${t(z,e)}</span></button>`).join('')}</nav>`
}
function searchTool(){
  const mail=route.kind==='mail'&&pocket.letters.length
  const q=mail?tray:route.kind==='gallery'?wall:null
  if(isMobile()&&q&&(q.find||q.query))return iconBtn('dismiss-search',t('结束搜索','End search'),'x','search-tool')
  return iconBtn('search',mail?t('搜索画笺','Search letters'):t('搜索画作','Search paintings'),'zoom','search-tool')
}
function header(){
  return `<header class="masthead measure">
    ${brand()}
    <div class="actions top-actions">
    ${searchTool()}
    ${language()}${iconBtn('options',t('外观与设置','Appearance and settings'),'more','options')}
    </div></header>`
}
function bar(title,buttons='',cls=''){
  return `<header class="feature ${cls}">
  ${button('back',t('返回','Back'),'back','back text-button',definition(t('返回','Back')))}
  <div role="heading" aria-level="1" class="feature-title" tabindex="-1" title="${h(title)}">${h(title)}</div>
  <div class="actions">${buttons}${language()}</div></header>`
}
function recovery(){return '<div id="disk-state" hidden></div>'}
function updateLook(){
  const dark=night(),home=route.kind==='home',s=currentScene()
  root.classList.toggle('night',dark)
  root.classList.toggle('en',en())
  root.classList.toggle('large',pocket.largerLabels)
  root.lang=t('zh-Hans','en')
  root.dataset.page=route.kind
  const paper=dark?'1B201E':home?s.background:'F8F6EE'
  root.style.setProperty('--paper','#'+paper)
  root.style.setProperty('--colour','#'+(dark?'F7A087':home?s.accent:'AB351F'))
  root.style.setProperty('--button','#'+(dark?'F5A58B':home?s.accent:'B23C23'))
  $('meta[name=theme-color]').content=route.kind==='quiet'?'#101311':'#'+paper
  tint()
  document.title=t('寄景','Fieldpost')+' · '+screenTitle()
}
let hideNotice=0
function clearNotice(){
  clearTimeout(hideNotice)
  $('#notices').replaceChildren()
}
function notice(message,symbol='check',undo=false){
  clearNotice()
  $('#notices').innerHTML=`<div class="notice">${ih(symbol)}<span>${h(message)}</span>${undo?button('undo',t('撤销','Undo'),'','simple'):''}</div>`
  hideNotice=setTimeout(clearNotice,undo?8200:3450)
}
let disposals=[]
function watch(el,event,fn,opt){
  el.addEventListener(event,fn,opt)
  disposals.push(()=>el.removeEventListener(event,fn,opt))
}
function measure(el,fn){
  if(!el)return
  let previous=''
  const run=()=>{
    if(!el.isConnected)return
    const {width:w,height:h}=el.getBoundingClientRect()
    if(w>0&&h>0&&previous!==w+' '+h){
      previous=w+' '+h
      fn(w,h)
    }
  }
  const ro=new ResizeObserver(run)
  ro.observe(el)
  disposals.push(()=>ro.disconnect())
  run()
}
function dispose(){
  for (const clear of disposals.splice(0))clear()
}
const focusKey=el=>el?.dataset?.restore||el?.dataset?.do
const focusedAction=()=>focusKey(document.activeElement)
function focusAction(action){
  if(action)noScroll($$('[data-restore],[data-do]',app).find(el=>focusKey(el)===action&&el.offsetWidth))
}
function remember(){
  route.scroll=$('[data-scroll]',app)?.scrollTop||0
  route.restore=focusedAction()||route.restore
}
function readTitle(){
  return t('寄景','Fieldpost')+' · '+screenTitle()
}
function activeArt(){
  switch(route.kind){
    case 'home':return left(currentScene())
    case 'study':case 'cut':return nth(route.n)
    case 'compare':return (route.target?right:left)(scenes[route.p])
    case 'compose':return catalogue.get(route.letter.painting)
    case 'quiet':return nth(route.owner.n)
    default:return null
  }
}
function screenTitle(){
  const tab=primaryTabs.find(([k])=>route.kind===k)
  if(route.kind==='home')return sceneTitle(currentScene())
  if(tab)return t(tab[1],tab[2])
  if(route.kind==='index')return t('二十四景','Encounters')
  if(route.kind==='compare')return sceneTitle(scenes[route.p])
  if(route.kind==='cut')return t('取枚邮票','Choose a stamp')
  return activeArt()?pick(activeArt().name):t('画笺','Card')
}
// Entries hold transient zoom and scroll references. History itself stores only an opaque sequence id.
const wall={query:'',group:'',saved:false,dense:false,scroll:0}
const tray={query:'',scroll:0}
const visit=uuid(),trace=new Map()
let sequence=0,route={kind:'home',serial:0},browserNavigation=false
function recordStep(push=false){
  route.serial=++sequence
  trace.set(sequence,route)
  try{
    if(browserNavigation)history[push?'pushState':'replaceState']({visit,serial:sequence},'')
  }catch{browserNavigation=false}
  if(trace.size>90)trace.delete(trace.keys().next().value)
}
function tabOf(k){
  const cur=route.kind===k
  return {kind:k,scroll:cur?0:k==='gallery'?wall.scroll:k==='mail'?tray.scroll:0}
}
function leave(){
  remember()
  if(route.kind==='gallery')wall.scroll=route.scroll
  if(route.kind==='mail')tray.scroll=route.scroll
  if(route.kind==='compose')storeNow()
  clearNotice()
  if(leaf.open)leaf.close()
}
function go(next,base=false){
  leave()
  next.prev=base?null:route
  route=next
  recordStep(true)
  draw(true)
}
function goTab(name){
  if(name===route.kind){$('[data-scroll]')?.scrollTo(0,0);return}
  go(tabOf(name),true)
}
let arrival=null
function back(after=null){
  if(leaf.open){leaf.close();return}
  if(!route.prev)return
  const prev=route.prev
  if(browserNavigation&&history.state?.visit===visit&&trace.has(prev.serial)){
    arrival=after
    history.back()
  }else{
    leave();route=prev;recordStep();draw(true,true)
    after?.()
  }
}
window.addEventListener('popstate',ev=>{
  if(ev.state?.visit!==visit)return
  const target=trace.get(ev.state.serial)
  if(!target)return
  if(leaf.open){
    leaf.close()
    if(arrival===null){recordStep(true);return}
  }
  const was=route,after=arrival
  arrival=null
  leave()
  route=target
  if(route.kind==='compose' && was.prev!==target){
    const current=pocket.letters.find(l=>l.id===route.letter.id)
    if(current)route.letter={...current}
    else if(route.wasKept){route=tabOf('mail');recordStep()}
  }
  draw(true,true)
  after?.()
})
