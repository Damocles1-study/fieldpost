function draw(resetFocus=false,returning=false){
  const kind=route.kind,tab=primaryTabs.some(v=>v[0]===kind)
  if(!resetFocus&&!returning&&app.firstChild)remember()
  const key=focusedAction()
  dispose()
  updateLook()
  app.className=(tab?'shell ':'')+'screen-'+kind
  let html='',connect=()=>{}
  switch(kind){
    case 'home':html=wander();connect=startWander;break
    case 'index':html=indexPage();connect=startIndex;break
    case 'gallery':html=gallery();connect=startGallery;break
    case 'mail':html=lettersPage();connect=startMail;break
    case 'study':html=study();connect=startStudy;break
    case 'quiet':html=viewer();connect=startViewer;break
    case 'compare':html=compare();connect=startCompare;break
    case 'cut':html=cutPage();connect=startCut;break
    case 'compose':html=editor();connect=startEditor;break
  }
  app.innerHTML=tab?header()+html+navigation():html
  connect()
  const scroll=$('[data-scroll]',app)
  if(scroll&&route.scroll)scroll.scrollTop=route.scroll
  if(route.autofocus){
    route.autofocus=false
    noScroll($('.seek input',app))
  }else if(returning&&route.restore)focusAction(route.restore)
  else if(resetFocus)noScroll($('.feature-title,h1',app))
  else if(key)focusAction(key)
  if(problem||$('#disk-state'))reportStorage()
}
function resizeSheet(){
  const focus=document.activeElement
  const id=focus?.id
  const selection=(id&&typeof focus.selectionStart==='number')?[focus.selectionStart,focus.selectionEnd]:null
  if(leaf.open){redrawOnClose=true;return}
  draw(false)
  if(id&&document.getElementById(id)){
    const fresh=document.getElementById(id)
    noScroll(fresh)
    if(selection)fresh.setSelectionRange(...selection)
  }
}
mobileMedia.addEventListener('change',resized)
systemNight.addEventListener('change',()=>{if(pocket.skin==='automatic')updateLook()})
recordStep()
draw()
window.deskReady=true
