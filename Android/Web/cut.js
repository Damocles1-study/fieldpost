// The square is kept in museum-image coordinates throughout editing. The little
// photograph in the stamp and the rectangle over the original use this same square.
function openCut(a){
  const edit=route.kind==='compose'&&route.letter.painting===a.id
  go({kind:'cut',n:a.number,piece:edit?route.letter.piece:zoomOf(a),edit})
}
function steps(what,less,more,reset){
  return [iconBtn(what+':-1',less,'minus'),iconBtn(what+':1',more,'plus'),iconBtn(what+':0',reset,'reset')]
}
function slideRange(what,label,range,buttons,value,extra=''){
  return `<div class="tuning ${extra}">
    ${buttons[0]}<input type="range" id="${what}" ${definition(label)} ${range} value="${value}">
    ${buttons[1]}${buttons[2]}</div>`
}
function cutPage(){
  const a=activeArt()
  const buttons=steps('scale',t('缩小取景框','Smaller frame'),t('扩大取景框','Larger frame'),t('还原取景','Reset crop'))
  const download=button('stamp-file',t('存为 PNG','Save PNG'),'send','text-button',definition(t('只保存这枚邮票','Save the stamp alone')))
  const detail=(m,i)=>{
    const title=pick(m.label)
    return `<button class="specimen" data-do="motif:${i}" ${definition(title,title+' · '+(i+1))}>
      ${plate(a,cutSquare(a,m))}<span>${h(title)}</span></button>`
  }
  return `${bar(t('取枚邮票','Choose a stamp'),download)}
    <main data-scroll><div class="cut-desk measure">
      <div class="cut-board">
        <div class="workbench">
          <div class="finder" tabindex="0" role="group" aria-describedby="cut-info" ${definition(t('邮票取景框','Stamp frame'))}>
            ${plate(a,a.zone,false,'',pick(a.alt))}
            <span class="window"><i></i><i></i><i></i><i></i></span>
          </div>
          <span class="visually-hidden" id="cut-info">${t('用方向键移动，用加减号改变大小。数字一、二、三选局部。','Use arrows to move and plus or minus to resize. Keys 1 to 3 choose a detail.')}</span>
        </div>
        <div class="cut-scale">
          <span title="${h(pick(a.name))}">${h(pick(a.name))}</span>
          ${slideRange('frame-size',t('取景大小','Frame size'),'min=".075" max="1" step=".001"',buttons,localSize(a,route.piece))}
        </div>
      </div>
      <section class="cut-shelf">
        <div class="specimen-proof">
          <div class="fresh-stamp">${stamp(a,route.piece)}</div>
          <h1>${h(pick(route.piece.label))}</h1>
        </div>
        <div class="samples" role="group" aria-label="${t('三处局部','Three details')}">${a.details.map(detail).join('')}</div>
        <div class="cut-ctas">${button('accept-stamp',route.edit?t('贴上画笺','Use on card'):t('用这枚','Use stamp'),'check','primary')}
          ${route.edit?'':button('start-letter',t('写张画笺','Write a card'),'pen','text-button')}</div>
      </section></div></main>`
}
const sameSquare=(a,b)=>Math.abs(a.x-b.x)+Math.abs(a.y-b.y)+Math.abs(a.side-b.side)<.000001
function showCrop(piece){
  const a=activeArt(),z=a.zone,m=route.piece=piece
  const img=$('.fresh-stamp .ticket svg')
  const q=cutSquare(a,m),window=$('.finder .window')
  img.setAttribute('viewBox',[q.x,q.y,q.w,q.h].join(' '))
  $('.specimen-proof h1').textContent=pick(m.label)
  const dim=clamp(100*localSize(a,m),7.5,100)
  $('#frame-size').value=dim/100
  $('#frame-size').setAttribute('aria-valuetext',Math.round(dim)+'%')
  const left=(q.x-z.x)/z.w,top=(q.y-z.y)/z.h,w=q.w/z.w,hh=q.h/z.h
  const size=$('.finder').getBoundingClientRect().width*w
  window.style.cssText=`left:${100*left}%;top:${100*top}%;width:${100*w}%;height:${100*hh}%;--arm:${clamp(size*.15,4,18)}px;--thick:${clamp(size*.049,1.8,4)}px`
  const read=(left+w/2)*100,down=(top+hh/2)*100
  $('.finder').setAttribute('aria-label',t('取景框','Stamp frame')+' · '+pick(m.label)+', '+read.toFixed(0)+'%, '+down.toFixed(0)+'%')
  $$('.specimen').forEach((btn,i)=>btn.setAttribute('aria-pressed',String(sameSquare(a.details[i],m))))
  $('[data-do="scale:-1"]').disabled=dim<=7.501
  $('[data-do="scale:1"]').disabled=dim>=99.99
}
function sizeCrop(side){
  const a=activeArt(),p=route.piece
  showCrop(setCut(a,p.x*a.width,p.y*a.height,side))
}
function scaleCrop(direction){
  if(direction===0)showCrop(activeArt().details[0])
  else sizeCrop(localSize(activeArt(),route.piece)*Math.pow(1.15,direction))
}
function nudgeCrop(dx,dy,step=.015){
  const p=route.piece,a=activeArt(),d=Math.min(a.zone.w,a.zone.h)*step
  showCrop(setCut(a,p.x*a.width+dx*d,p.y*a.height+dy*d,localSize(a,p)))
}
function startCut(){
  const a=activeArt(),z=a.zone,span=Math.min(z.w,z.h)
  const rack=$('.cut-desk'),canvas=$('.workbench'),finder=$('.finder')
  rack.style.setProperty('--art-shape',z.h/z.w)
  rack.classList.toggle('long-art',aspect(z)>1.87)
  measure(canvas,(w,h)=>{
    const dst=contained(z,w,h)
    finder.style.width=dst.w+'px'
    finder.style.height=dst.h+'px'
    showCrop(route.piece)
  })
  function measured(pt){return {x:z.x+z.w*pt.x/pt.w,y:z.y+z.h*pt.y/pt.h}}
  function begin(pt,e){
    const {x,y}=measured(pt),q=cutSquare(a,route.piece)
    const cx=q.x+q.w/2,cy=q.y+q.w/2,dx=x-cx,dy=y-cy
    const metric=z.w/pt.w,threshold=Math.min(q.w*.32,metric*(e.pointerType==='mouse'?11:17))
    const corner=Math.abs(Math.abs(dx)-q.w/2)<=threshold&&Math.abs(Math.abs(dy)-q.w/2)<=threshold
    const inset=Math.abs(dx)<=q.w/2&&Math.abs(dy)<=q.w/2
    const ox=inset&&!pt.pinch?dx:x-cx,oy=inset&&!pt.pinch?dy:y-cy
    const signX=dx>=0?1:-1,signY=dy>=0?1:-1
    return {x,y,cx,cy,ox,oy,inside:inset,k:q.w/span,corner:corner&&!pt.pinch,
      signX,signY,px:cx-signX*q.w/2,py:cy-signY*q.h/2}
  }
  touchPlane(finder,{
    start:begin,
    move(pt,base,src,dx,dy,magnification){
      const {x,y}=measured(pt),{signX,signY,px,py}=src
      if(pt.pinch){showCrop(setCut(a,src.cx+x-src.x,src.cy+y-src.y,src.k*magnification));return}
      if(src.corner){
        const maximum=Math.min(signX>0?(z.x+z.w-px):(px-z.x),signY>0?(z.y+z.h-py):(py-z.y))
        const d=clamp(Math.max((x-px)*signX,(y-py)*signY),span*.075,maximum)
        showCrop(setCut(a,px+signX*d/2,py+signY*d/2,d/span))
      }else showCrop(setCut(a,src.inside?x-src.ox:x,src.inside?y-src.oy:y,src.k))
    },
    tap(pt){
      const q=cutSquare(a,route.piece),{x,y}=measured(pt)
      if(x<q.x||y<q.y||x>q.x+q.w||y>q.y+q.h)showCrop(setCut(a,x,y,localSize(a,route.piece)))
    }
  })
  watch(finder,'wheel',e=>{
    if(!e.ctrlKey&&!e.metaKey&&$('main').scrollHeight>$('main').clientHeight+1)return
    e.preventDefault()
    sizeCrop(localSize(a,route.piece)*Math.exp(-e.deltaY*(e.ctrlKey?.013:.0026)))
  },{passive:false})
  const scale=$('#frame-size')
  watch(scale,'input',()=>sizeCrop(scale.valueAsNumber))
  watch(document,'keydown',e=>{
    if(e.defaultPrevented||leaf.open||e.isComposing||e.ctrlKey||e.altKey||e.metaKey||e.target.matches('input'))return
    const dir={ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,-1],ArrowDown:[0,1]}
    if(Object.hasOwn(dir,e.key))nudgeCrop(...dir[e.key],e.shiftKey?.06:.015)
    else if(['+','=','-','_','0'].includes(e.key))scaleCrop(e.key==='0'?0:'-_'.includes(e.key)?-1:1)
    else if(/^[123]$/.test(e.key))showCrop(a.details[+e.key-1])
    else if(e.key==='Enter'&&e.target===finder)acceptCrop(false)
    else return
    e.preventDefault()
  })
}
function acceptCrop(write){
  const a=activeArt(),{prev,edit,piece}=route
  if(edit){
    if(prev.kind!=='compose'||prev.letter.painting!==a.id){back();return}
    if(!sameSquare(prev.letter.piece,piece)){
      prev.letter.piece=piece
      prev.wasKept=true
      saveCard(prev.letter)
    }
    back()
  }else{
    pocket.clippings[a.id]=piece
    scheduleSave()
    back(()=>{if(write)invite(a);else notice(t('邮票已换好','Stamp updated'))})
  }
}
function cutAction(key,opt){
  switch(key){
    case 'motif':showCrop(activeArt().details[+opt]);break
    case 'scale':scaleCrop(+opt);break
    case 'stamp-file':offerStamp(activeArt(),route.piece);break
    case 'accept-stamp':acceptCrop(false);break
    case 'start-letter':acceptCrop(true);break
    default:return false
  }
  return true
}
