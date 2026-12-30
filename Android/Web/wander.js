function wander(){
  const scene=currentScene(),a=left(scene),english=en(),drop=!english&&[3,7,12,18].includes(scene.number)
  const lines=pick(scene.heading).split('\n')
  const eyebrow=english?`<b>${n2(scene.number)}</b><i></i>${h(scene.group[1])}`:h(runOn(scene,1))
  const title=`<h1 tabindex="-1" class="display${drop?' columns':''}${lines[1].length===1?' short':''}" aria-label="${h(sceneTitle(scene))}"><span>${h(lines[0])}</span><span>${h(lines[1])}</span></h1>`
  return `<main class="wander" data-scroll><div class="spread measure${drop?' top-down':''}" data-view="${scene.number}">
    <div class="opening">
      <div class="kicker" lang="en">${eyebrow}</div>
      ${title}
      <p class="verse">${textLines(pick(scene.verse))}</p>
      <div class="calls">${writeButton(a)}${compareButton(a)}${bookmark(a,'mini-only')}</div>
    </div>
    <figure class="hero">
      <button class="hero-photo painting" data-restore="cover" data-do="study:${a.number}" ${definition(t('看全画','View')+' · '+pick(a.name),t('看全画','View painting'))} aria-describedby="word-picture">
        ${fragment(a,sceneWindow(scene,1.14))}
      </button>
      <figcaption class="visually-hidden" id="word-picture">${h(pick(a.alt))}</figcaption>
      <button class="side-stamp" data-do="cut:${a.number}" ${definition(t('选取邮票','Choose stamp')+' · '+pick(zoomOf(a).label),t('从画里取一枚邮票','Cut a stamp from the painting'))}>${stamp(a)}</button>
    </figure>
    <div class="turn">
       <button data-do="index" class="number" ${definition(t('二十四景','All encounters')+' · '+scene.number+' / '+scenes.length,t('二十四景','All encounters'))}>
         <span>${n2(scene.number)}</span><i></i><span>${scenes.length}</span>
       </button>${arrows()}
    </div>
    <div class="caption">
      <button class="signature" data-restore="signature" data-do="study:${a.number}">
       <span>${h(pick(a.name))}</span><small>${h(byline(a,pocket.locale))}</small>
      </button>
      <div class="actions">${bookmark(a)}${iconBtn('study:'+a.number,t('看全画','View painting'),'expand')}</div>
    </div>
  </div></main>`
}
function fitLine(el,max,min){
  if(!el||!el.isConnected||!el.offsetWidth)return
  el.style.fontSize=''
  const initial=getComputedStyle(el)
  let size=parseFloat(initial.fontSize)
  const intrinsic=el.getBoundingClientRect().width
  if(intrinsic>max&&max>0){
    size=Math.max(min,Math.floor(size*max/intrinsic*10)/10)
    el.style.fontSize=size+'px'
  }
}
function startWander(){
  const picture=$('.hero-photo'),opening=$('.opening'),head=$('.display'),spread=$('.spread')
  const a=activeArt(),p=pageOf(a)
  measure(picture,(w,h)=>{
    $('img',picture).style.cssText=positionImage(a,sceneWindow(p,w/h))
    spread.style.setProperty('--fw',w+'px')
    spread.style.setProperty('--fh',h+'px')
  })
  const calls=$('.calls',spread)
  function fitButtons(){
    if(!calls.isConnected)return
    calls.classList.remove('one-symbol','no-symbols','compact-space')
    const last=$(isMobile()?'.keep':'.text-button',calls)
    const right=Math.min(calls.getBoundingClientRect().right,innerWidth-5)
    for(const step of ['one-symbol','no-symbols','compact-space']){
      if(last.getBoundingClientRect().right<=right+.5)break
      calls.classList.add(step)
    }
  }
  function sync(){
    if(!head.isConnected)return
    fitButtons()
    const w=(isMobile()?head:opening).getBoundingClientRect().width
    const lines=$$('span',head)
    lines.forEach(el=>el.style.fontSize='')
    if(isMobile()){
      const both=lines[0].offsetWidth+lines[1].offsetWidth
      const limit=w-2
      if(en()){
        fitLine(lines[0],w-7,27)
        fitLine(lines[1],w-7,25)
      }else if(!head.classList.contains('columns')&&both>limit){
        const s=Math.floor(parseFloat(getComputedStyle(lines[0]).fontSize)*limit/both*10)/10
        lines.forEach(el=>el.style.fontSize=Math.max(32,s)+'px')
      }
      return
    }
    const desktop=opening.getBoundingClientRect().width
    if(en()){
      fitLine(lines[0],desktop*.73,32)
      fitLine(lines[1],desktop*.955,31)
    }else{
      fitLine($('.kicker'),desktop*.625,13)
    }
    const verse=$('.verse')
    if(verse){
      verse.style.fontSize=''
      const width=verse.getBoundingClientRect().width
      const s=parseFloat(getComputedStyle(verse).fontSize)
      if(width>desktop*.95)verse.style.fontSize=Math.max(13.5,s*desktop*.95/width)+'px'
    }
  }
  measure(calls,fitButtons)
  measure(isMobile()?head:opening,sync)
  document.fonts.ready.then(sync)
  swipePage($('.spread'))
}
function turn(delta){
  let title=''
  const quiet=route.kind==='quiet'
  const v=quiet?route.owner:route
  switch(v.kind){
    case 'home':pocket.page=mod(pocket.page+delta,scenes.length);scheduleSave();break
    case 'study': {
      const list=v.filtered?searchArt():works
      if(!list.length){
        goTab('gallery')
        return
      }
      const index=list.findIndex(a=>a.number===v.n)
      let next
      if(index>=0)next=list[mod(index+delta,list.length)]
      else next=delta>0?list.find(a=>a.number>v.n)||list[0]:[...list].reverse().find(a=>a.number<v.n)||list.at(-1)
      v.n=next.number
      v.mapArt=null
      v.lens=lens()
      v.edges=false
      break
    }
    case 'compare':v.p=mod(v.p+delta,scenes.length);v.lenses=[lens(),lens()];v.split=.5;break
    default:return
  }
  v.scroll=route.scroll=0
  const key=focusedAction()
  draw(true)
  if(key==='next'||key==='prev')focusAction(key)
  if(!noMotion.matches){
    const host=$('.spread,.study,.duo,.viewer')
    host?.animate([{opacity:.58,transform:'translateX('+delta*9+'px)'},{opacity:1,transform:'none'}],{duration:235,easing:'cubic-bezier(.18,.7,.22,1)'})
  }
  live.textContent=screenTitle()
}
function openWork(number){
  const a=nth(number)
  if(route.kind==='compare')route.target=number%2===0
  go({kind:'study',n:number,filtered:route.kind==='gallery',lens:lens(),edges:false})
}
function openPair(a){
  go({kind:'compare',p:pageOf(a).number-1,mode:'side',linked:true,target:a.number%2===0,lenses:[lens(),lens()],split:.5})
}
function indexPage(){
  return `${bar(t('漫游','Wander'))}<main class="pages measure" data-scroll>
    <div class="section-header">${heading(t('二十四景','Encounters'))}<span class="set-note">${t('寄景','Fieldpost')}<i></i>${t('全卷','I – XXIV')}</span></div>
    <div class="pair-list">${scenes.map(s=>`<button class="pair-link" data-do="visit:${s.number}" ${s.number===pocket.page+1?'aria-current="page"':''}>
      <span class="two">${[left(s),right(s)].map(a=>ticket(a,zoomOf(a),true)).join('')}</span>
      <span class="folio-title"><em>${n2(s.number)}</em>${h(sceneTitle(s))}</span>
    </button>`).join('')}</div>
  </main>`
}
function startIndex(){
  if(!route.scroll&&pocket.page>3){
    const active=$('.pair-link[aria-current]')
    active?.scrollIntoView({block:'center',inline:'nearest',behavior:'instant'})
  }
}
let preventTapUntil=0
function swipePage(area,allowed=()=>true){
  let start=null
  watch(area,'touchstart',e=>{
    const q=e.touches[0]
    start=e.touches.length===1&&allowed()&&!e.target.closest('[role="slider"],input,textarea,.side-stamp')?
      {x:q.clientX,y:q.clientY,t:performance.now()}:null
  },{passive:true})
  watch(area,'touchcancel',()=>{start=null},{passive:true})
  watch(area,'touchend',e=>{
    if(!start||!e.changedTouches.length)return
    const q=e.changedTouches[0],dx=q.clientX-start.x,dy=q.clientY-start.y
    if(allowed()&&performance.now()-start.t<680&&Math.abs(dx)>53&&Math.abs(dx)>Math.abs(dy)*1.8){
      preventTapUntil=performance.now()+240
      turn(dx<0?1:-1)
    }
    start=null
  },{passive:true})
}
