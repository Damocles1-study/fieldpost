// The envelope borrows its insert from the current encounter. It is also
// the first action in an empty tray. Everything here stays on this device.
function envelope(a){
  const frame=paperWindow(a.recto,{w:.802,h:.56},{x:a.centre[0],y:a.centre[1],zoom:1})
  return `<button class="envelope" data-do="compose:${a.number}" ${definition(t('写第一张画笺','Write your first card')+' · '+pick(a.name))}>
    <span class="flap"></span>
    <span class="insert">${plate(a,frame,true)}</span>
    <span class="fold-left"></span><span class="fold-right"></span>
    <span class="fold"></span>${bird()}</button>`
}
function emptyMail(){
  const a=left(currentScene())
  return `<main data-scroll class="new-mail"><div class="enclosure measure">${envelope(a)}
    <div class="recipient">${heading(t('信匣','Letters'))}
    <p>${t('第一张，写给谁？','Who will you write to first?')}</p>
    <div class="row">${writeButton(a)}${button('pick-art',t('选一幅画','Pick a painting'),'','text-button')}</div>${recovery()}</div>
  </div></main>`
}
function lettersPage(){
  if(!pocket.letters.length)return emptyMail()
  return `<main class="letters measure" data-scroll>
    <section class="exhibit-title mail-title">
      ${heading(t('信匣','Letters'),searchLetters().length)}
      ${searchBox('mail',tray.query)}
      <div class="wall-tools">${button('pick-art',t('新建','New'),'pen','primary slim')}</div>
    </section>
    ${recovery()}
    <section class="drawers" aria-label="${t('画笺','Cards')}"></section>
  </main>`
}
const lookupLetter=id=>pocket.letters.find(l=>l.id===id)
const languageFont=value=>hasHan(value)?'song':'roman'
function prettyDate(modified){
  return new Intl.DateTimeFormat(t('zh-CN','en-GB'),{month:'short',day:'numeric',year:'numeric'}).format((modified+appleEpoch)*1000)
}
function mailEntry(l){
  const a=catalogue.get(l.painting),title=subject(l)
  const tint='#'+stock[l.stock][0]
  const note=t('继续写','Edit')+' · '+title+' · '+pick(a.name)
  return `<article class="filed ${l.format}" data-entry="${l.id}">
    <button data-do="write:${l.id}" class="sheet-pair" ${definition(note,note)} style="--card-color:${tint}">
      ${l.format==='postcard'?'<canvas class="verso"></canvas>':''}<canvas class="recto"></canvas>
    </button>
    <div class="row">
      <button data-do="write:${l.id}" class="file-name" tabindex="-1" aria-hidden="true" title="${h(note)}">
        <span class="${languageFont(title)}">${h(title)}</span>
        <small><i hidden>${ih('warn')}</i>${h(prettyDate(l.modified))} · ${h(pick(a.name))}</small>
      </button>
      ${iconBtn('letter-menu:'+l.id,t('画笺操作','Letter actions')+' · '+title,'more')}
    </div>
  </article>`
}
let shelfObserver,chosenLetter=null
const presentedLetters=new WeakMap()
const sameIssue=(old,current)=>!!old&&!!current&&old.id===current.id&&old.modified===current.modified&&
  old.posted===current.posted&&comparable(old)===comparable(current)
function changedMessage(current){
  return current?t('这张笺已在另一页改过，请重新选择。','Edited in another tab. Choose the card again.'):
    t('这张笺已在另一页移出。','Removed in another tab.')
}
function cancelOldChoice(reason){
  if(leaf.open){
    redrawOnClose=true
    leaf.close()
  }
  chosenLetter=null
  incoming=backupPacket=null
  notice(reason,'warn')
}
function resolveIssue(id,button){
  // The rendered entry and all its submenus share one immutable edition.
  const selected=leaf.contains(button)?chosenLetter:presentedLetters.get(button.closest('[data-entry]'))
  syncPocket()
  const current=lookupLetter(id)
  if(problem==='moved'||problem==='damaged'){cancelOldChoice(failureText());return null}
  if(!sameIssue(selected,current)){cancelOldChoice(changedMessage(current));return null}
  return selected
}
async function paintStored(entry,l){
  if(!entry.isConnected)return
  const a=catalogue.get(l.painting)
  const [img]=await Promise.all([loaded(a,true),loadType()])
  if(!entry.isConnected||entry.dataset.visible!=='yes')return
  const print=impression(l,img)
  const scale=Math.min(.72,Math.max(.36,entry.clientWidth*Math.min(2.6,devicePixelRatio+.25)/1480))
  const front=$('.recto',entry),back=$('.verso',entry)
  if(back)print.proof(back,true,scale)
  print.proof(front,false,scale)
  $('i',entry).hidden=print.layout.fits
  if(!print.layout.fits){
    const link=$('.sheet-pair',entry)
    link.setAttribute('aria-label',t('文字超出纸面','Text too long')+' · '+link.title)
  }
  entry.classList.add('painted')
}
function showLetters(top=false){
  const shelf=$('.drawers')
  if(!shelf)return
  const list=searchLetters()
  shelfObserver?.disconnect()
  const map=new Map(list.map(l=>[l.id,l]))
  $('.mail-title sup').textContent=list.length
  if(top)$('.letters').scrollTop=0
  if(!list.length){
    shelf.innerHTML=emptyState('zoom',t('没找到画笺','No letters found'),'all-mail',t('清除搜索','Clear search'))
    return
  }
  shelf.innerHTML=list.map(mailEntry).join('')
  shelfObserver=new IntersectionObserver(entries=>{
    for(const {target,isIntersecting} of entries){
      target.dataset.visible=isIntersecting?'yes':'no'
      if(isIntersecting){
        paintStored(target,map.get(target.dataset.entry)).catch(()=>{if(target.isConnected)notice(t('预览无法打开。','Could not open preview.'),'warn')})
      }else{
        target.classList.remove('painted')
        for(const c of $$('canvas',target))c.width=c.height=1
      }
    }
  },{root:$('.letters'),rootMargin:'400px 0px'})
  for(const entry of $$('.filed',shelf)){
    presentedLetters.set(entry,structuredClone(map.get(entry.dataset.entry)))
    shelfObserver.observe(entry)
  }
}
function startMail(){
  const panel=$('.letters')
  if(!panel)return
  panel.classList.toggle('searching',!!(tray.query||tray.find))
  showLetters()
  connectSearch('mail',showLetters)
  disposals.push(()=>{shelfObserver?.disconnect();shelfObserver=null})
}
function editCard(l){
  if(!l)return
  go({kind:'compose',letter:structuredClone(l),backSide:false,wasKept:recorded(l)})
}
function invite(a){editCard(newCard(a))}
function letterMenu(l){
  chosenLetter=l
  const name=subject(l)
  sheet('letter-actions',name,`<div class="line-list">
    ${menuRow('write:'+l.id,t('继续写','Edit'),'pen')}
    ${menuRow('duplicate:'+l.id,t('制作副本','Duplicate'),'repeat')}
    ${menuRow('outputs:'+l.id,t('导出','Export'),'send')}
    ${menuRow('discard:'+l.id,t('移出信匣','Remove from Letters'),'trash','','danger')}
  </div>`)
}
function requestRemove(l){
  sheet('confirm',t('移出信匣？','Remove from Letters?'),`<p class="confirm-text">${h(subject(l))}</p>
    <div class="sheet-actions">
      ${button('close',t('保留','Keep'),'','text-button')}
      ${button('discard-now:'+l.id,t('移出信匣','Remove'),'trash','primary slim dangerous')}
    </div>`)
}
function dropCard(l){
  leaf.close()
  const pos=pocket.letters.findIndex(v=>v.id===l.id)
  if(pos<0)return
  if(problem==='moved'||problem==='damaged'){notice(failureText(),'warn');return}
  removed={note:l,i:pos}
  pocket.letters.splice(pos,1)
  scheduleSave(true)
  if(!pocket.letters.length){tray.find=false;tray.query=''}
  draw(false)
  notice(problem?failureText():t('已移出信匣','Letter removed'),problem?'warn':'trash',true)
}
function doubleCard(l){
  leaf.close()
  const other={...structuredClone(l),id:uuid(),modified:now()}
  pocket.letters.unshift(other)
  scheduleSave(true)
  route.scroll=0
  draw(true)
  if(!problem)notice(t('副本已放在最前面','Copy placed first'),'repeat')
}
function outputMenu(l){
  const q=handwriting(l)
  if(!q.fits){
    if(route.kind==='compose'){notice(needsSpace(l),'warn');return}
    sheet('confirm',t('文字超出纸面','Text too long'),`<p>${h(needsSpace(l))}</p>
      <div class="sheet-actions">${button('write:'+l.id,t('继续写','Edit'),'pen','primary slim')}</div>`)
    return
  }
  const {w,h:ht}=cardSizes[l.format],two=l.format==='postcard'
  const pixels=w*2+' × '+ht*(two?4:2)+' px'+(two?t(' · 正反相连',' · Both sides'):'')
  const mm=w/10+' × '+ht/10+' mm'+(two?t(' · 两页',' · 2 pages'):'')
  const a4='210 × 297 mm · '+t('裁切线','Trim marks')
  const id=route.kind==='compose'?'current':l.id
  sheet('outputs',t('导出画笺','Export card'),`<div class="line-list">
    ${menuRow('file:'+id+':png',t('图像 PNG','Image PNG'),'gallery',pixels)}
    ${menuRow('file:'+id+':pdf',t('原大 PDF','Actual size PDF'),'page',mm)}
    ${menuRow('file:'+id+':sheet',t('打印 A4','A4 print sheet'),'scissors',a4)}
  </div>`)
}
function editorialBar(l){
  const kept=recorded(l),a=catalogue.get(l.painting)
  const label=kept?t('完成','Done'):t('存入信匣','Keep')
  const save=button('keep-letter',label,'','text-button',definition(t('存入信匣','Save in Letters')))
  const exportNow=button('outputs:current',t('导出','Export'),'send','primary slim',definition(t('导出画笺','Export card')))
  const head=isMobile()&&pick(a.name).length>(en()?12:6)?t('画笺','Card'):pick(a.name)
  return bar(head,save+exportNow,'editorial-bar')
}
function switchInput(name,checked,label){
  return `<label class="lever" aria-label="${h(label)}"><input type="checkbox" id="${name}" role="switch" ${definition(label)} ${checked?'checked':''}><i></i></label>`
}
function editor(){
  const l=route.letter,a=catalogue.get(l.painting)
  const field=(name,label)=>`<div class="name-line"><label for="card-${name}">${label}</label>
    <input id="card-${name}" type="text" autocomplete="off" value="${h(l[name])}" enterkeyhint="next"></div>`
  const pair=(title,options)=>`<div class="option-line" role="group" aria-label="${h(title)}">
    <span>${h(title)}</span><div class="choices">${options}</div></div>`
  const swatches=Object.entries(stock).map(([key,v])=>`<button class="ink-sample" data-do="stock:${key}" style="--tint:#${v[0]};--mark:#${v[1]}"
    ${definition(v[4+pocket.locale],v[4+pocket.locale])}>${ih('check')}</button>`).join('')
  const type=Object.entries(faces).map(([k,v])=>button('letter-type:'+k,pick(v),'','choice '+k)).join('')
  const languages=['中文','English'].map((v,i)=>button('caption:'+i,v,'','choice','lang="'+(i?'en':'zh-Hans')+'"')).join('')
  const templates=Object.keys(formatNames).map((k,i)=>button('format:'+k,pick(formatNames[k]),['sheet','portrait','over'][i],'choice',definition(pick(formatNames[k])))).join('')
  const slide=steps('resize-paper',t('缩小画面','Zoom out'),t('放大画面','Zoom in'),t('还原画面','Reset framing'))
  return `${editorialBar(l)}
    <main class="writing">
      <div class="mat">
        <div class="mat-tools">
          <div class="choices" role="group" aria-label="${t('纸式','Layout')}">${templates}</div>
          ${iconBtn('check-proof',t('预览画笺','Preview card'),'expand')}
        </div>
        <div class="card-space"><div class="card-paper">
          <canvas class="wet-ink" role="img"></canvas>
          <div class="drag-art" role="group" tabindex="0" ${definition(t('拖动重新取景，双击还原','Drag to reframe. Double tap to reset.'))}></div>
          <button class="reframe" type="button" data-do="cut:${a.number}" ${definition(t('换邮票','Change stamp'))}></button>
          <button class="edit-words" type="button" data-do="focus-message" ${definition(t('写寄语','Write message'))}></button>
        </div></div>
        <div class="frame-tools">
          ${button('fit',t('全画','Fit'),'fit','text-button')}
          ${slideRange('image-zoom',t('画面缩放','Painting scale'),'min="1" max="4" step=".01"',slide,1)}
          <span class="back-label" hidden>${t('背面','Back of card')}</span>
          ${button('flip',t('翻面','Flip'),'flip','text-button')}
        </div>
      </div>
      <div class="inspector" data-scroll>
        <div class="stationery">
          <div class="letter-content" role="group" aria-label="${t('画笺文字','Card text')}">
          ${field('to',t('称呼','To'))}
          <div class="note-field">
            <div class="row"><label for="card-message">${t('寄语','Message')}</label>
              ${iconBtn('suggest',t('用原来的短句','Use suggested message'),'quote','small-tool')}</div>
            <textarea id="card-message" placeholder="${t('写几句话','Write a few lines')}" rows="4" autocapitalize="sentences">${h(l.message)}</textarea>
          </div>
          <p id="fit-advice" role="status" hidden></p>
          ${field('from',t('署名','From'))}
          </div>
          <div class="date-line">
            <label for="card-date">${t('日期','Date')}</label>
            <input type="date" id="card-date" min="0001-01-01" max="9999-12-31" value="${dayString(l.paperDay)}">
            ${switchInput('is-dated',l.dated,t('显示日期','Include date'))}
          </div>
          ${pair(t('笺色','Paper'),swatches)}
          ${pair(t('字样','Type'),type)}
          ${pair(t('题签','Caption'),languages)}
          ${stampOffer(a,l.piece,true)}
          <div class="stored" hidden>${ih('mail')}<span id="stored-line"></span></div>
          ${recovery()}
        </div>
      </div>
    </main>`
}
function reflectKeep(){
  if(route.kind!=='compose')return
  const saved=recorded(route.letter)
  $('.stored').hidden=!!problem||!saved
  $('[data-do="keep-letter"] span').textContent=saved?t('完成','Done'):t('存入信匣','Keep')
  reportStorage()
}
function fractionBox(target,box,form){
  target.style.cssText=`left:${box.x*100/form.w}%;top:${box.y*100/form.h}%;width:${box.w*100/form.w}%;height:${box.h*100/form.h}%`
}
function positionCard(canvas,room,form){
  const q=room.getBoundingClientRect()
  const fit=contained(form,q.width,q.height)
  canvas.style.width=fit.w+'px'
  canvas.style.height=fit.h+'px'
  return fit
}
let revise=null
function reviseLetter(change,{text=false,inkOnly=false}={}){
  const l=route.letter,prev=comparable(l)
  change(l)
  if(comparable(l)===prev)return
  route.wasKept=true
  if(text&&l.format==='postcard')route.backSide=true
  saveCard(l)
  revise?.(inkOnly)
}
function startEditor(){
  const l=route.letter,a=catalogue.get(l.painting),room=$('.card-space'),paper=$('.card-paper')
  const canvas=$('.wet-ink'),mat=$('.mat'),picture=$('.drag-art'),date=$('#card-date')
  const message=$('#card-message'),note=$('#fit-advice'),zoom=$('#image-zoom')
  let img=null,rafID=0,layout=null,painted=''
  function geometry(){
    const form=cardSizes[l.format],back=l.format==='postcard'&&route.backSide
    mat.classList.toggle('vertical-card',l.format==='portrait')
    mat.closest('.writing').classList.toggle('portrait-edit',l.format==='portrait')
    positionCard(paper,room,form)
    const [x,y,w]=form.seal
    fractionBox(picture,form.well,form)
    fractionBox($('.reframe'),roundBox(x-w*.51,y-w*.597,w*1.02,w*1.194),form)
    fractionBox($('.edit-words'),form.writing,form)
    for(const el of [$('.reframe'),$('.edit-words')])el.hidden=l.format==='postcard'&&!back
    picture.hidden=back
    paper.style.background='#'+stock[l.stock][0]
    picture.classList.toggle('roomy',l.fitted)
    $('.frame-tools').classList.toggle('two-sides',l.format==='postcard')
    $('.back-label').hidden=!back
    $('[data-do="flip"]').hidden=l.format!=='postcard'
    $('[data-do="fit"]').hidden=back
    $('.tuning').hidden=back
    const names=[a.name[l.lang],byline(a,l.lang),back?'':a.alt[l.lang]]
    if(l.format!=='postcard'||back)names.push(...(layout?.fits?personalLines(l):[note.textContent]),dateLine(l))
    canvas.setAttribute('aria-label',names.filter(Boolean).join(' · '))
  }
  function setFraming(){
    const fit=$('[data-do="fit"]'),f=paperPosition(l),reset=$('[data-do="resize-paper:0"]')
    fit.setAttribute('aria-pressed',String(l.fitted))
    fit.title=l.fitted?t('填满画框','Fill image area'):t('保留整幅画','Fit entire painting')
    fit.setAttribute('aria-label',fit.title)
    fit.querySelector('span').textContent=l.fitted?t('填满','Fill'):t('全画','Fit')
    zoom.value=l.fitted?1:f.zoom
    zoom.setAttribute('aria-valuetext',l.fitted?t('全画','Whole image'):Math.round(f.zoom*100)+'%')
    $('[data-do="resize-paper:-1"]').disabled=l.fitted||f.zoom<=1
    $('[data-do="resize-paper:1"]').disabled=!l.fitted&&f.zoom>=4
    reset.disabled=!l.fitted&&!l.focus
    picture.classList.toggle('roomy',l.fitted)
  }
  function render(){
    rafID=0
    if(!img||!canvas.isConnected||route.kind!=='compose')return
    const scale=clamp(paper.getBoundingClientRect().width*Math.max(1.6,Math.min(devicePixelRatio,3))/cardSizes[l.format].w,.74,2)
    impression(l,img,layout).proof(canvas,route.backSide,scale)
    canvas.dataset.ready='yes'
    if(!noMotion.matches&&painted!==''&&painted!==l.format+route.backSide){
      canvas.animate([{opacity:.38,transform:'scale(.982)'},{opacity:1,transform:'none'}],{duration:187,easing:'ease-out'})
    }
    painted=l.format+route.backSide
  }
  function queue(){
    if(!rafID)rafID=requestAnimationFrame(render)
  }
  function update(inkOnly=false){
    if(!canvas.isConnected)return
    if(!inkOnly){
      layout=handwriting(l)
      mat.classList.toggle('overfull',!layout.fits)
      note.hidden=layout.fits
      const issue=layout.fits?null:fitProblem(l)
      note.textContent=issue?.text||''
      for(const key of ['to','message','from','group']){
        const group=key==='group'
        const field=group?$('.letter-content'):$('#card-'+key)
        const invalid=!!issue&&(group?!issue.fields.length:issue.fields.includes(key))
        field.setAttribute('aria-invalid',String(invalid))
        if(invalid)field.setAttribute('aria-describedby','fit-advice')
        else field.removeAttribute('aria-describedby')
      }
      $('[data-do="outputs:current"]').disabled=!layout.fits
      $('[data-do="check-proof"]').disabled=!layout.fits
      $('[data-do="suggest"]').hidden=l.message===seed(a,l.lang)
      $('[data-do="letter-type:columns"]').hidden=!(l.lang===0||l.script==='columns'||hasHan(l.to+l.message+l.from))
      for(const [action,value] of [['format',l.format],['stock',l.stock],['letter-type',l.script],['caption',l.lang]]){
        for(const b of $$('[data-do^="'+action+':"]'))b.setAttribute('aria-pressed',String(b.dataset.do===action+':'+value))
      }
      if(message.value!==l.message)message.value=l.message
      $('#is-dated').checked=l.dated
      date.hidden=!l.dated
      if(date.value!==dayString(l.paperDay))date.value=dayString(l.paperDay)
      geometry()
    }
    setFraming()
    reflectKeep()
    queue()
  }
  revise=update
  update()
  measure(room,()=>{geometry();queue()})
  Promise.all([loaded(a),loadType()]).then(([original])=>{
    if(canvas.isConnected){img=original;update()}
  }).catch(()=>{if(canvas.isConnected)notice(t('画面未能载入。','The painting did not load.'),'warn')})
  for(const key of ['to','message','from']){
    const field=$('#card-'+key)
    let composing=false
    function edit(){
      if(field.value.length>capacity||encodeText(field.value).length>capacity){
        field.value=l[key]
        notice(t('文字超过单张画笺的储存上限。','This text is too long to store.'),'warn')
        return
      }
      reviseLetter(v=>v[key]=field.value,{text:true})
    }
    watch(field,'input',()=>{if(!composing)edit()})
    watch(field,'compositionstart',()=>composing=true)
    watch(field,'compositionend',()=>{composing=false;edit()})
    watch(field,'keydown',e=>{
      if(e.isComposing||e.keyCode===229)return
      if(key!=='message'&&e.key==='Enter'){e.preventDefault();if(key==='to')message.focus();else field.blur()}
    })
  }
  watch($('#is-dated'),'change',e=>reviseLetter(q=>q.dated=e.target.checked,{text:true}))
  watch(date,'change',()=>{
    const n=Number(date.value.replaceAll('-',''))
    if(validDay(n))reviseLetter(q=>{
      q.paperDay=n
      q.posted=clamp(+dayDate(n)/1000,-62135596800,253402300799)-appleEpoch
    },{text:true})
    else date.value=dayString(l.paperDay)
  })
  watch(date,'blur',()=>{date.value=dayString(l.paperDay)})
  watch(zoom,'input',()=>setPaperZoom(zoom.valueAsNumber))
  watch(picture,'keydown',e=>{
    if(e.isComposing||e.metaKey||e.altKey||e.ctrlKey||e.defaultPrevented)return
    const arrows={ArrowLeft:[1,0],ArrowRight:[-1,0],ArrowUp:[0,1],ArrowDown:[0,-1]}
    if(Object.hasOwn(arrows,e.key)){
      const well=cardSizes[l.format].well
      const size=Math.min(well.w,well.h)*(e.shiftKey?.19:.045)
      const [x,y]=arrows[e.key]
      if(!l.fitted)reviseLetter(q=>q.focus=panPosition(q,paperPosition(q),x*size,y*size),{inkOnly:true})
    }else if(['+','=','-','_','0'].includes(e.key))resizePaper(e.key==='0'?0:'-_'.includes(e.key)?-1:1)
    else if(['Enter',' '].includes(e.key))reviseLetter(q=>q.fitted=!q.fitted)
    else return
    e.preventDefault()
  })
  touchPlane(picture,{
    start(){return {f:paperPosition(l),whole:l.fitted}},
    move(pt,base,original,dx,dy,factor){
      if(original.whole&&!pt.pinch)return
      const frame=cardSizes[l.format].well
      const f={...original.f,zoom:clamp((original.whole?1:original.f.zoom)*factor,1,4)}
      const focus=panPosition(l,f,dx*frame.w/pt.w,dy*frame.h/pt.h)
      reviseLetter(q=>{q.fitted=false;q.focus=focus},{inkOnly:true})
    },
    twice(){resizePaper(0)}
  })
  watch(picture,'wheel',e=>{
    if(!e.ctrlKey&&!e.metaKey&&isMobile())return
    e.preventDefault()
    setPaperZoom((l.fitted?1:paperPosition(l).zoom)*Math.exp(-e.deltaY*(e.ctrlKey?.013:.0025)))
  },{passive:false})
  disposals.push(()=>{revise=null;cancelAnimationFrame(rafID)})
}
function setPaperZoom(z){
  reviseLetter(q=>{q.fitted=false;q.focus={...paperPosition(q),zoom:clamp(z,1,4)}},{inkOnly:true})
}
function resizePaper(d){
  if(!d){reviseLetter(q=>{delete q.focus;q.fitted=false},{inkOnly:true});return}
  const l=route.letter,scale=l.fitted?1:paperPosition(l).zoom
  setPaperZoom(scale*Math.pow(1.16,d))
}
function keepLetter(){
  if(route.kind!=='compose')return
  const l=route.letter
  route.wasKept=true
  const ok=recorded(l)?storeNow():saveCard(l,true)
  reflectKeep()
  if(ok)back(()=>notice(t('已存入信匣','Saved in Letters'),'mail'))
  else notice(failureText(),'warn')
}
function replaceSeed(l){
  const seedText=seed(catalogue.get(l.painting),l.lang)
  if(!l.message.trim()){reviseLetter(l=>l.message=seedText,{text:true});return}
  sheet('confirm',t('换成原来的短句？','Replace your message?'),`<p class="confirm-text">${textLines(seedText)}</p>
    <div class="sheet-actions">${button('close',t('保留原文','Keep mine'),'','text-button')}
    ${button('replace-seed',t('替换','Replace'),'','primary slim dangerous')}</div>`)
}
function previewCard(){
  const l=route.letter
  const flip=l.format==='postcard'?button('peek-back',t('翻面','Flip'),'flip','text-button'):''
  sheet('final-card',t('预览画笺','Preview card'),`<div class="press-proof"><canvas role="img" aria-label="${h($('.wet-ink').getAttribute('aria-label'))}"></canvas></div>
    <div class="press-bottom">${flip}${button('outputs:current',t('导出','Export'),'send','primary')}</div>`)
  const host=$('.press-proof'),canvas=$('canvas',host)
  const paint=async ()=>{
    const [img]=await Promise.all([loaded(catalogue.get(l.painting)),loadType()])
    if(!canvas.isConnected)return
    impression(l,img).proof(canvas,route.backSide,2)
    canvas.setAttribute('aria-label',$('.wet-ink').getAttribute('aria-label'))
  }
  function size(){
    if(!canvas.isConnected)return
    positionCard(canvas,host,cardSizes[l.format])
  }
  const measureProof=new ResizeObserver(size)
  measureProof.observe(host)
  size()
  paint()
  const change=$('[data-do="peek-back"]',leaf)
  change?.addEventListener('click',()=>{
    route.backSide=!route.backSide
    revise()
    paint()
  })
  leaf.addEventListener('close',()=>{measureProof.disconnect();canvas.width=canvas.height=1},{once:true})
}
function mailAction(key,arg,other,btn){
  const l=route.letter
  const fromTray=arg!=='current'&&['write','letter-menu','duplicate','discard','discard-now','outputs','file'].includes(key)
  const offer=fromTray?resolveIssue(arg,btn):l
  if(fromTray&&!offer)return true
  switch(key){
    case 'pick-art':wall.group=wall.query='';wall.saved=wall.find=false;wall.scroll=0;goTab('gallery');break
    case 'write':if(leaf.open)leaf.close();editCard(offer);break
    case 'letter-menu':letterMenu(offer);break
    case 'duplicate':doubleCard(offer);break
    case 'discard':requestRemove(offer);break
    case 'discard-now':dropCard(offer);break
    case 'all-mail':tray.query='';tray.find=false;draw();break
    case 'format':if(l.format!==arg){route.backSide=false;reviseLetter(q=>q.format=arg)}break
    case 'flip':route.backSide=!route.backSide;revise();break
    case 'fit':reviseLetter(q=>q.fitted=!q.fitted);break
    case 'resize-paper':resizePaper(+arg);break
    case 'letter-type':reviseLetter(q=>q.script=arg,{text:true});break
    case 'stock':reviseLetter(q=>q.stock=arg,{text:true});break
    case 'caption':reviseLetter(q=>changeCaption(q,Number(arg)),{text:true});break
    case 'focus-message':$('#card-message').focus();break
    case 'suggest':replaceSeed(l);break
    case 'replace-seed':leaf.close();reviseLetter(q=>q.message=seed(catalogue.get(q.painting),q.lang),{text:true});break
    case 'keep-letter':keepLetter();break
    case 'outputs':outputMenu(offer);break
    case 'file':exportCard(offer,other);break
    case 'check-proof':previewCard();break
    case 'peek-back':break
    default:return false
  }
  return true
}
