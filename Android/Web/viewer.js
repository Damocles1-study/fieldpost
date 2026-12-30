// All pointers are measured in the local, displayed coordinate space. Rebase
// whenever a finger lands or lifts, so a pinch can turn into a one-finger pan.
function touchPlane(area,operations){
  const fingers=new Map()
  let base=null,datum=null,moved=false,wasPinch=false,t0=0,previousTap=null
  function point(){
    const box=area.getBoundingClientRect()
    const [a,b]=Array.from(fingers.values())
    return {x:(b?(a.x+b.x)/2:a.x)-box.left,y:(b?(a.y+b.y)/2:a.y)-box.top,
      gap:b?Math.max(3,Math.hypot(b.x-a.x,b.y-a.y)):1,w:box.width,h:box.height,pinch:!!b}
  }
  function capture(e){
    base=point()
    datum=operations.start?.(base,e)
  }
  watch(area,'pointerdown',e=>{
    if(e.button!==0||fingers.size>1||operations.block?.(e))return
    if(!fingers.size){moved=wasPinch=false;t0=performance.now()}
    else {wasPinch=true;previousTap=null}
    fingers.set(e.pointerId,{x:e.clientX,y:e.clientY})
    area.setPointerCapture(e.pointerId)
    area.classList.add('held')
    capture(e)
  })
  watch(area,'pointermove',e=>{
    if(!fingers.has(e.pointerId))return
    fingers.set(e.pointerId,{x:e.clientX,y:e.clientY})
    const pt=point(),dx=pt.x-base.x,dy=pt.y-base.y
    if(!wasPinch&&!moved&&Math.hypot(dx,dy)<(e.pointerType==='mouse'?2:5))return
    moved=true
    operations.move?.(pt,base,datum,dx,dy,pt.gap/base.gap)
  })
  function end(e){
    if(!fingers.has(e.pointerId))return
    const pt=point()
    fingers.delete(e.pointerId)
    if(fingers.size){capture(e);return}
    area.classList.remove('held')
    const ms=performance.now()
    if(moved||wasPinch){
      previousTap=null
      if(operations.blockClick)preventTapUntil=ms+230
    }
    if(e.type==='pointerup'){
      if(!moved&&!wasPinch&&ms-t0<540){
        const repeated=previousTap&&ms-previousTap.time<304&&Math.hypot(pt.x-previousTap.x,pt.y-previousTap.y)<32
        if(repeated){
          previousTap=null
          operations.twice?.(pt,e)
        }else{
          previousTap={x:pt.x,y:pt.y,time:ms}
          operations.tap?.(pt,e)
        }
      }else if(moved&&!wasPinch&&ms-t0<670){
        const dx=pt.x-base.x,dy=pt.y-base.y
        if(Math.abs(dx)>56&&Math.abs(dx)>1.9*Math.abs(dy))operations.swipe?.(dx<0?1:-1)
      }
    }
    operations.end?.(moved||wasPinch,e)
  }
  for(const name of ['pointerup','pointercancel','lostpointercapture'])watch(area,name,end)
}
const lens=()=>({x:.5,y:.5,z:1})
const magnification=[1,1.33,1.67,2,2.5,3,4,5,6,8,10,12]
const maxPower=magnification.at(-1)
const lensStep=(z,d)=>d>0?magnification.find(v=>v>z+.005)??maxPower:d<0?[...magnification].reverse().find(v=>v<z-.005)??1:1
function quiescent(){return route.kind==='quiet'}
function studyState(){return quiescent()?route.owner:route}
function currentLens(k){
  const v=studyState()
  return v.kind==='compare'?v.lenses[k??Number(v.target)]:v.lens
}
function controls() {
  return `<div class="magnify">${iconBtn('power:-1',t('缩小','Zoom out'),'minus')}
    ${button('power:0','100%','','percent',definition(t('复原大小','Reset zoom')))}
    ${iconBtn('power:1',t('放大','Zoom in'),'plus')}</div>`
}
function updateMagnifier(){
  if(!$('.magnify'))return
  const v=studyState(),f=currentLens(),name=v.kind==='compare'&&!v.linked?
    (v.target?t('第二幅','Second'):t('第一幅','First'))+' · ':''
  $('.percent span').textContent=Math.round(f.z*100)+'%'
  $('.percent').setAttribute('aria-label',name+t('复原大小','Reset zoom')+' '+Math.round(f.z*100)+'%')
  $('[data-do="power:-1"]').disabled=f.z<=1.001
  $('[data-do="power:1"]').disabled=f.z>=maxPower-.01
  if(v.kind==='compare'){
    $$('.companion').forEach((q,i)=>q.classList.toggle('target',i===Number(v.target)&&!v.linked))
    const b=$('[data-do="choose-glass"]')
    if(b){
      b.hidden=v.linked
      b.querySelector('span').textContent=n2((v.target?right:left)(scenes[v.p]).number)
      b.setAttribute('aria-label',t('切换画作','Switch painting')+' · '+pick(activeArt().name))
    }
  }
}
function frameBox(node,r){node.style.cssText=`left:${r.x}px;top:${r.y}px;width:${r.w}px;height:${r.h}px`}
function pushGlass(next,k){
  const v=studyState()
  const z=clamp(next.z,1,maxPower),b=.5/z
  const f={z,x:clamp(next.x,b,1-b),y:clamp(next.y,b,1-b)}
  if(v.kind==='compare'){
    if(k!==undefined)v.target=!!k
    v.lenses[Number(v.target)]=f
    if(v.linked)v.lenses[1-Number(v.target)]={...f}
  }else v.lens=f
  refreshGlass()
}
function zoomButton(amount){
  const f=currentLens()
  pushGlass({...f,z:lensStep(f.z,amount)})
}
function looking(a,k=0){
  return `<div class="looking" data-lens="${k}" tabindex="0" role="group" ${definition(pick(a.name)+' · '+t('双击缩放，方向键平移','Double tap to zoom. Arrow keys move the view.'))}>
    <div class="scope painting">${fragment(a,a.recto,false,pick(a.alt))}</div>
  </div>`
}
let lenses=[]
function refreshGlass(){
  lenses.forEach(repaint=>repaint())
  updateMagnifier()
}
function activateGlass(host,a,k,edges=false){
  const container=$('.scope',host),img=$('img',host),r=edges?photo(a):a.recto
  const quiet=quiescent(),pair=route.kind==='compare'
  function projection(f,w,h){
    const fit=contained(r,w,h),width=fit.w*f.z,height=fit.h*f.z
    const vw=Math.min(width,w),vh=Math.min(height,h)
    return {vw,vh,width,height,cx:clamp(f.x,.5*vw/width,1-.5*vw/width),cy:clamp(f.y,.5*vh/height,1-.5*vh/height)}
  }
  function repaint(){
    const f=currentLens(k),{width:w,height:h}=host.getBoundingClientRect()
    if(!(w>0&&h>0))return
    const {vw,vh,width,height,cx,cy}=projection(f,w,h)
    frameBox(container,roundBox((w-vw)/2,(h-vh)/2,vw,vh))
    const actual=roundBox(r.x+(cx-.5*vw/width)*r.w,r.y+(cy-.5*vh/height)*r.h,r.w*vw/width,r.h*vh/height)
    img.style.cssText=positionImage(a,actual)
    const map=$('.chart i')
    if(map){
      const u=vw/width,t=vh/height
      map.style.cssText=`width:${u*100}%;height:${t*100}%;left:${(cx-u/2)*100}%;top:${(cy-t/2)*100}%`
      const portion=Math.round(cx*100)
      map.parentElement.setAttribute('aria-valuenow',portion)
      map.parentElement.setAttribute('aria-valuetext',portion+'%')
    }
    host.classList.toggle('movable',f.z>1.001)
  }
  function select(){
    if(pair&&Number(route.target)!==k){route.target=!!k;updateMagnifier()}
  }
  function at(pt){
    const f=currentLens(k)
    const {width,height,cx,cy}=projection(f,pt.w,pt.h)
    return {x:cx+(pt.x-pt.w*.5)/width,y:cy+(pt.y-pt.h*.5)/height,z:f.z}
  }
  function place(pt,f,zoom){
    const z=clamp(zoom,1,maxPower),fit=contained(r,pt.w,pt.h)
    pushGlass({x:f.x-(pt.x-pt.w*.5)/(fit.w*z),y:f.y-(pt.y-pt.h*.5)/(fit.h*z),z},k)
  }
  lenses.push(repaint)
  measure(host,repaint)
  watch(host,'focus',select)
  touchPlane(host,{
    start(pt){select();return at(pt)},
    move(pt,base,f,dx,dy,s){if(f.z>1||pt.pinch)place(pt,f,f.z*s)},
    swipe(d){if(!pair&&currentLens().z===1)turn(d)},
    twice(pt){const f=at(pt);place(pt,f,f.z>1?1:2.5);if(quiet)showTools()},
    tap(){if(quiet)toggleTools()}
  })
  watch(host,'keydown',e=>{
    if(e.metaKey||e.ctrlKey||e.altKey||e.defaultPrevented)return
    const f=currentLens(k),step=(e.shiftKey?.42:.16)/f.z
    if(e.key.startsWith('Arrow')&&f.z>1){
      const x=f.x+(e.key==='ArrowRight'?step:e.key==='ArrowLeft'?-step:0)
      const y=f.y+(e.key==='ArrowUp'?-step:e.key==='ArrowDown'?step:0)
      pushGlass({...f,x,y},k)
    }else if(e.key==='Enter'||e.key===' '){
      if(quiet)toggleTools()
      else if(pair)openWork(a.number)
      else go({kind:'quiet',owner:route})
    }else return
    e.preventDefault()
  })
  watch(host,'wheel',e=>{
    if(e.altKey)return
    if(!e.ctrlKey&&!e.metaKey&&!quiet&&currentLens(k).z<=1&&$('main').scrollHeight>$('main').clientHeight+1)return
    e.preventDefault()
    const q=host.getBoundingClientRect()
    const pt={x:e.clientX-q.left,y:e.clientY-q.top,w:q.width,h:q.height}
    const f=at(pt)
    place(pt,f,f.z*Math.exp(-e.deltaY*(e.deltaMode?.14:e.ctrlKey?.013:.0025)))
  },{passive:false})
}
function startGlasses(){
  lenses=[]
  const v=studyState()
  if(v.kind==='compare'){
    const s=scenes[v.p]
    $$('.looking').forEach((host,i)=>activateGlass(host,i?right(s):left(s),i))
  }else activateGlass($('.looking'),activeArt(),0,v.edges)
  updateMagnifier()
  disposals.push(()=>lenses=[])
}
function stampOffer(a,detail=zoomOf(a),editing=false){
  return `<button class="take-stamp" data-do="cut:${a.number}">
    ${ticket(a,detail)}
    <span><b>${editing?t('换邮票','Change stamp'):t('取枚邮票','Choose a stamp')}${ih('next')}</b>
      <em>${h(pick(detail.label))}</em></span></button>`
}
function edgeButton(a){
  if(!a.margin.some(v=>v>0))return '<span></span>'
  const label=route.edges?t('收起画外边缘','Trim edges'):t('含画外边缘','Show edges')
  return button('edges',label,'cut','text-button',selected(route.edges,definition(label,label)))
}
function study(){
  const a=activeArt(),s=pageOf(a)
  const flat=ratio(a)>1.89&&innerWidth/innerHeight<2.22
  const museum=t('画面描述与馆藏信息','Description and credits')
  return `${bar(sceneTitle(s),arrows('work'))}
  <main data-scroll><div class="measure study${flat?' flat':''}">
    <div class="study-art">
      ${looking(a)}
      ${isMobile()&&ratio(a)>1.77?overview(a):''}
      <div class="glass-bar">${edgeButton(a)}
        ${controls()}${iconBtn('quiet',t('只看画','Hide distractions'),'expand')}
      </div>
    </div>
    <section class="study-id">
      <div class="work-line"><em>${n2(a.number)}</em><i></i>${h(pick(a.date))}${bookmark(a)}</div>
      <div class="work-title">
        <h1>${h(pick(a.name))}</h1>
        <p>${h(pick(a.artist))}</p>
        <button data-do="accession:${a.number}" class="provenance" ${definition(pick(a.museum)+' · '+museum,museum)}>${h(pick(a.museum))}${ih('info')}</button>
      </div>
      ${stampOffer(a)}
      <div class="study-cta">${writeButton(a)}${compareButton(a)}</div>
    </section>
  </div></main>`
}
function overview(a){
  const r=route.edges?photo(a):a.recto
  return `<div class="chart-line">
    <div class="chart painting" role="slider" tabindex="0" aria-label="${t('在全画上移动视野','Move across the whole work')}" aria-valuemin="0" aria-valuemax="100" style="aspect-ratio:${r.w}/${r.h};--image-h:${100*r.h/r.w}%;--image-w:${r.w/r.h}">
      ${fragment(a,r,true)}<i></i>
    </div>
  </div>`
}
function startStudy(){
  const a=activeArt()
  const chart=$('.chart'),study=$('.study'),r=route.edges?photo(a):a.recto
  study.style.setProperty('--height-ratio',1/aspect(r))
  study.classList.toggle('horizontal',aspect(r)>1.1)
  study.classList.toggle('has-map',!!chart)
  if(chart){
    const power=clamp(aspect(r)*.86,1.72,4.5)
    if(route.mapArt!==a.id&&route.lens.z===1){
      route.mapArt=a.id
      route.lens={x:clamp((a.centre[0]*a.width-r.x)/r.w,.5/power,1-.5/power),y:.5,z:power}
    }
    const seek=pt=>pushGlass({x:pt.x/pt.w,y:pt.y/pt.h,z:route.lens.z>1?route.lens.z:power})
    touchPlane(chart,{start:seek,move:seek})
    watch(chart,'keydown',e=>{
      const f=route.lens
      if(e.key==='Home'||e.key==='End')pushGlass({x:e.key==='Home'?0:1,y:.5,z:f.z===1?power:f.z})
      else if(e.key==='ArrowLeft'||e.key==='ArrowRight'){
        pushGlass({...f,x:f.x+(e.key==='ArrowRight'?1:-1)*.24/f.z,z:f.z===1?power:f.z})
      }else return
      e.preventDefault()
    })
  }
  startGlasses()
}
function viewer(){
  const a=activeArt()
  return `<main class="viewer darkroom">
    ${looking(a)}
    <header>
      ${iconBtn('back',t('退出静观','Exit viewer'),'shrink')}
      <div class="viewer-text"><h1 tabindex="-1">${h(pick(a.name))}</h1><small>${h(byline(a,pocket.locale))}</small></div>
      ${bookmark(a)}</header>
    <footer>${arrows('work')}${controls()}</footer>
  </main>`
}
let quietTimer
function hideTools(){
  if($('.darkroom')&&!$(CSS.supports('selector(:focus-visible)')?'.darkroom button:focus-visible':'.darkroom button:focus'))$('.darkroom').classList.add('unlit')
}
function showTools(){
  clearTimeout(quietTimer)
  $('.darkroom')?.classList.remove('unlit')
  quietTimer=setTimeout(hideTools,2870)
}
function toggleTools(){
  if($('.darkroom.unlit'))showTools()
  else hideTools()
}
function runDarkroom(){
  showTools()
  disposals.push(()=>clearTimeout(quietTimer))
  watch(app,'pointermove',e=>{if(e.pointerType==='mouse'&&!e.buttons)showTools()})
  watch(app,'focusin',e=>{if(e.target.closest('button'))showTools()})
  watch(app,'keydown',e=>{if(e.key!=='Escape')showTools()})
}
function startViewer(){startGlasses();runDarkroom()}
function duoLabel(a,overlay){
  const title=pick(a.name),text=byline(a,pocket.locale)
  return `<div class="duo-label">
    <button data-do="study:${a.number}" class="plaque" title="${h(title+' · '+text)}">
      <span>${h(title)}</span><small>${h(text)}</small></button>
    <div class="actions">${bookmark(a)}${iconBtn('study:'+a.number,t('单看','View')+' · '+title,overlay?'next':'expand')}</div>
  </div>`
}
function compareModes(over){
  return `<div class="choices" role="group" aria-label="${t('对看方式','Compare')}">
    ${button('duo:side',t('并排','Side by side'),'compare','choice',selected(!over,definition(t('并排','Side by side'))))}
    ${button('duo:overlay',t('叠看','Overlay'),'over','choice',selected(over,definition(t('叠看','Overlay'))))}
  </div>`
}
function pairTools(over){
  if(over)return `<div class="magnify reveal-tools">
    ${iconBtn('split:-1',t('向左移','Move left'),'previous')}
    ${button('split:0','50%','','percent',definition(t('回到中间','Centre')))}
    ${iconBtn('split:1',t('向右移','Move right'),'next')}</div>`
  const label=route.linked?t('解除联动','Unlink zoom'):t('联动缩放','Link zoom')
  return `<div class="actions" role="group" aria-label="${t('缩放','Zoom')}">
    ${button('choose-glass','','switch','text-button','hidden')}
    ${iconBtn('link',label,route.linked?'link':'unlink','',selected(route.linked))}
    ${controls()}</div>`
}
const useRail=r=>!isMobile()&&r*innerHeight<innerWidth*.96
function compare(){
  const s=scenes[route.p],a=left(s),b=right(s),ar=ratio(a),br=ratio(b)
  const r=Math.sqrt(ar*br)
  const over=route.mode==='overlay'
  const rail=over&&useRail(r)
  let art=''
  if(over){
    const desc=t('左幅','Left')+' · '+pick(a.name)+' / '+t('右幅','Right')+' · '+pick(b.name)
    art=`<div class="veil">
      <div class="comparison" data-restore="comparison" role="slider" tabindex="0" aria-valuemin="0" aria-valuemax="100" ${definition(desc)}>
        <div class="painting">${fragment(b,cropped(b.recto,r))}</div>
        <div class="painting leading">${fragment(a,cropped(a.recto,r))}</div>
        <span class="seam"><i>${ih('switch')}</i></span>
      </div>
    </div>
    <div class="reveal-labels">${[a,b].map((p,i)=>`<div class="frame-label">
      <button class="thumb" data-do="study:${p.number}" tabindex="-1" aria-hidden="true">
        ${plate(p,p.recto,true)}
      </button>${duoLabel(p,true)}</div>`).join('')}</div>`
  }else{
    art=`<div class="twins">${[a,b].map((p,i)=>`<article class="companion ${ratio(p)<1.11?'with-column':'with-caption'}">
      ${looking(p,i)}${duoLabel(p,false)}</article>`).join('')}</div>`
  }
  return `${bar(sceneTitle(s),arrows('pair'))}
    <main data-scroll><div class="measure duo ${rail?'rail ':''}${over?'reveal':'parallel'}">
      ${art}
      <div class="duo-modes">${compareModes(over)}</div>
      <div class="duo-lenses">${pairTools(over)}</div>
      <p class="compare-note">${h(pick(s.note))}</p>
    </div></main>`
}
function splitAt(f){
  const el=$('.comparison')
  if(!el)return
  route.split=clamp(f,0,1)
  const n=Math.round(route.split*100)
  el.style.setProperty('--split',route.split*100+'%')
  el.setAttribute('aria-valuenow',n)
  el.setAttribute('aria-valuetext',t('左幅 ','Left ')+n+'%')
  $('.percent span').textContent=n+'%'
  $('[data-do="split:-1"]').disabled=n===0
  $('[data-do="split:1"]').disabled=n===100
}
function startReveal(ar,br){
  const holder=$('.veil'),el=$('.comparison')
  const r=Math.sqrt(ar*br)
  measure(holder,(w,h)=>{
    const actual=contained({w:r,h:1},w,h)
    el.style.width=actual.w+'px'
    el.style.height=actual.h+'px'
    $('.duo').style.setProperty('--reveal-size',actual.w+'px')
  })
  splitAt(route.split)
  const adjust=pt=>splitAt(pt.x/pt.w)
  touchPlane(el,{start:adjust,move:adjust})
  watch(el,'keydown',e=>{
    let v=route.split
    const step=e.shiftKey?.01:.05
    switch(e.key){
      case 'Home':v=0;break
      case 'End':v=1;break
      case 'ArrowRight':case 'ArrowUp':v+=step;break
      case 'ArrowLeft':case 'ArrowDown':v-=step;break
      case ' ':case 'Enter':v=.5;break
      default:return
    }
    e.preventDefault()
    splitAt(v)
  })
}
function startCompare(){
  const s=scenes[route.p],a=left(s),b=right(s),ar=ratio(a),br=ratio(b)
  const duo=$('.duo'),box=$('.twins')
  if(!box){
    const r=Math.sqrt(ar*br)
    duo.style.setProperty('--duo-height',1/r)
    watch(window,'resize',()=>duo.classList.toggle('rail',useRail(r)))
    startReveal(ar,br)
    return
  }
  const children=$$('.companion',box)
  const captions=$$('.duo-label',box)
  function size(){
    if(!box.isConnected)return
    if(isMobile()){
      const w=box.getBoundingClientRect().width
      const gap=parseFloat(getComputedStyle(box).rowGap)
      const min=[],ideal=[],ratioList=[ar,br]
      for(const [idx,node] of children.entries()){
        const side=node.classList.contains('with-column')
        const hh=captions[idx].getBoundingClientRect().height
        const cell=$('.looking',node).getBoundingClientRect().width||w
        const idealH=cell/ratioList[idx]
        min.push(side?Math.max(hh+8,Math.min(idealH,172)):Math.min(idealH,Math.max(138,w*.51))+hh)
        ideal.push(side?Math.max(hh+8,idealH):idealH+hh)
      }
      const m=min[0]+min[1],t=Math.max(ideal[0],min[0])+Math.max(ideal[1],min[1])
      duo.style.setProperty('--minimal',(m+gap+14)+'px')
      duo.style.setProperty('--both',(Math.max(m,t)+gap+14)+'px')
      const room=box.getBoundingClientRect().height-gap
      const part=clamp((room-m)/Math.max(1,t-m),0,1)
      children.forEach((node,i)=>node.style.height=(min[i]+Math.max(0,ideal[i]-min[i])*part)+'px')
      return
    }
    const gap=parseFloat(getComputedStyle(box).columnGap)
    const w=box.getBoundingClientRect().width-gap
    const gross=box.getBoundingClientRect().height
    const hh=gross-Math.max(...captions.map(el=>el.getBoundingClientRect().height))
    const aa=clamp(ar/(ar+br),.34,.66)
    const scale=Math.min(Math.max(150,hh),Math.max(w*aa/ar,w*(1-aa)/br))
    for(const [i,child] of children.entries()){
      const max=w*(i===0?aa:1-aa),width=clamp(scale*(i===0?ar:br),Math.min(max,232),max)
      child.style.width=width+'px'
      child.style.height=Math.min(gross,Math.max(126,scale)+captions[i].getBoundingClientRect().height)+'px'
    }
  }
  measure(box,size)
  captions.forEach(el=>measure(el,size))
  startGlasses()
}
function accession(a){
  const museum=pick(a.museum)
  const line=(key,value)=>`<div><dt>${h(key)}</dt><dd>${h(value)}</dd></div>`
  const out=(url,label)=>`<a rel="noopener noreferrer" href="${h(url)}">${h(label)}${ih('external')}</a>`
  sheet('accession',pick(a.name),`<div class="holding">
    <div class="held-plate" style="--r:${a.width/a.height}">${plate(a,photo(a),true)}</div>
    <div><h3>${h(byline(a,pocket.locale))}</h3><p>${h(pick(a.alt))}</p></div></div>
    <dl class="credit-list">
      ${line(t('馆藏题名','Catalogue title'),a.title)}
      ${line(t('收藏','Collection'),museum)}
      ${line(t('编号','Accession'),a.numberInCollection)}
      ${a.credit?line(t('来源','Credit'),a.credit):''}
    </dl>
    <div class="links">${out(a.source,t('馆藏记录','Museum record'))}${out(a.rights,a.license)}</div>`)
}
function viewAction(key,arg,btn){
  switch(key){
    case 'power':zoomButton(+arg);break
    case 'quiet':go({kind:'quiet',owner:route});break
    case 'edges':route.edges=!route.edges;route.lens=lens();draw();break
    case 'accession':accession(nth(+arg));break
    case 'choose-glass':route.target=!route.target;updateMagnifier();break
    case 'duo':if(route.mode!==arg){route.mode=arg;draw()}break
    case 'link':
      route.linked=!route.linked
      if(route.linked)pushGlass(currentLens())
      draw()
      break
    case 'split':splitAt(+arg?route.split+Number(arg)*.05:.5);break
    default:return false
  }
  return true
}
