function toggleLanguage(){
  pocket.locale=1-pocket.locale
  if(route.kind==='compose'&&!recorded(route.letter))changeCaption(route.letter,pocket.locale)
  scheduleSave()
  draw()
}
function noteBookmark(a,btn){
  mark(a)
  if(route.kind==='gallery'&&wall.saved){refreshGallery(true);return}
  for(const el of $$('[data-do="save:'+a.number+'"]',app)){
    const label=(saved(a)?t('取消收藏','Remove bookmark'):t('收藏','Bookmark'))+' '+pick(a.name)
    el.title=label
    el.setAttribute('aria-label',label)
    el.setAttribute('aria-pressed',String(saved(a)))
    el.innerHTML=ih(saved(a)?'saved':'mark')
  }
  live.textContent=(saved(a)?t('已收藏','Bookmarked'):t('取消收藏','Removed bookmark'))+' · '+pick(a.name)
}
function perform(action,btn,event){
  const [what,parameter,option]=action.split(':')
  const n=Number(parameter)
  switch(what){
    case 'home':case 'gallery':case 'mail':goTab(what);break
    case 'back':back();break
    case 'language':toggleLanguage();break
    case 'prev':turn(-1);break
    case 'next':turn(1);break
    case 'index':go({kind:'index'});break
    case 'visit':
      pocket.page=n-1;scheduleSave()
      if(route.prev?.kind==='home')back()
      else goTab('home')
      break
    case 'study':openWork(n);break
    case 'compare':openPair(nth(n));break
    case 'cut':openCut(nth(n));break
    case 'compose':invite(nth(n));break
    case 'save':noteBookmark(nth(n),btn);break
    case 'search':showSearch(false);break
    case 'close':leaf.close();break
    case 'options':showOptions();break
    case 'undo':undoRemove();break
    default:
      if(globalAction(what,parameter,btn))return
      if(wallAction(what,parameter,btn))return
      if(viewAction(what,parameter,btn))return
      if(cutAction(what,parameter,btn))return
      if(mailAction(what,parameter,option,btn))return
      break
  }
}
document.addEventListener('click',ev=>{
  if(performance.now()<preventTapUntil){ev.preventDefault();return}
  const target=ev.target.closest('[data-do]')
  if(!target||target.disabled)return
  perform(target.dataset.do,target,ev)
})
document.addEventListener('keydown',e=>{
  if(e.isComposing||e.keyCode===229||e.defaultPrevented||leaf.open||e.ctrlKey||e.metaKey||e.altKey)return
  const writing=e.target.closest('input,textarea,select,[contenteditable=true]')
  if(writing){
    if(e.key==='Escape'){e.preventDefault();e.target.blur()}
    return
  }
  if(e.key==='Escape'&&route.prev){e.preventDefault();back();return}
  if($('.looking',app)&&['-','_','+','=','0'].includes(e.key)){
    e.preventDefault();zoomButton(e.key==='0'?0:'-_'.includes(e.key)?-1:1);return
  }
  if(['ArrowLeft','ArrowRight'].includes(e.key)&&['home','study','compare','quiet'].includes(route.kind)){
    e.preventDefault();turn(e.key==='ArrowRight'?1:-1);return
  }
})
let incoming=null,backupPacket=null
const otherLettersChanged=()=>t('信匣已在另一页更新，请重新选择。','Letters changed in another tab. Please choose again.')
function sheet(kind,title,body){
  leaf.className='leaf '+kind
  leaf.innerHTML=`<div class="leaf-inner">
    <div class="sheet-top"><h2 id="leaf-title" tabindex="-1">${h(title)}</h2>
    ${iconBtn('close',t('关闭','Close'),'x')}</div>
    <div class="sheet-body">${body}</div>
  </div>`
  if(!leaf.open)leaf.showModal()
  noScroll($('#leaf-title',leaf))
}
leaf.addEventListener('click',e=>{
  if(e.target!==leaf)return
  const bounds=leaf.getBoundingClientRect()
  if(e.clientX<bounds.left||e.clientX>=bounds.right||e.clientY<bounds.top||e.clientY>=bounds.bottom)leaf.close()
})
leaf.addEventListener('close',()=>{
  if(leaf.open)return
  incoming=backupPacket=chosenLetter=null
  leaf.replaceChildren()
  leaf.className=''
  if(redrawOnClose){redrawOnClose=false;draw(false)}
})
function menuRow(action,label,symbol,annotation='',more='',option=''){
  return `<button class="menu-row ${more}" data-do="${h(action)}" ${option}>
    ${ih(symbol)}<span>${h(label)}${annotation?'<small>'+h(annotation)+'</small>':''}</span>${ih('next')}</button>`
}
function showOptions(){
  const total=pocket.letters.length,marks=pocket.marks.length
  const info=(en()?total+(total===1?' letter':' letters'):total+' 张画笺')+' · '+(en()?marks+(marks===1?' bookmark':' bookmarks'):marks+' 幅收藏')
  const styles=Object.entries(skinNames).map(([k,v])=>button('skin:'+k,pick(v),'','choice',selected(k===pocket.skin))).join('')
  const controls=`<div class="preferences">
    <div class="option-line">
      <span>${t('外观','Appearance')}</span>
      <div class="choices" role="group" aria-label="${t('外观','Appearance')}">${styles}</div>
    </div>
    <div class="option-line"><label for="reading-size">${t('加大字号','Larger labels')}</label>
      ${switchInput('reading-size',pocket.largerLabels,t('加大字号','Larger labels'))}</div>
    </div>`
  sheet('options-page',t('设置','Settings'),`${controls}
    ${problem?'<p class="fault">'+h(failureText())+'</p>':''}
    <div class="line-list">
      ${menuRow('backup',t('备份信匣','Back up Letters'),'send',info)}
      ${menuRow('load-pocket',t('合并备份','Merge backup'),'import')}
      ${removed?menuRow('undo',t('撤销移出','Undo removal'),'reset',subject(removed.note)):''}
      ${menuRow('tips',t('关于寄景','About Fieldpost'),'info')}
    </div>
    <p class="fine-print">${t('信匣保存在本机。备份含信件原文，请妥善保管。','Letters stay on this device. Backups include the full text. Keep them private.')}</p>`)
  $('#reading-size').addEventListener('change',e=>{
    pocket.largerLabels=e.target.checked
    scheduleSave()
    draw(false)
    updateLook()
  })
}
function guide(){
  const points=[
    ['wander','左右滑动翻页，点页码看二十四景。','Swipe or use the arrow keys. Tap the page number for all 24 encounters.'],
    ['zoom','点画细看，双击或捏合缩放。点馆名查原作。','Open a work and double tap or pinch to zoom. Select the museum for the original record.'],
    ['compare','链条让两幅画一起放大。叠看时拖动分界，两边都从画心取景。','Link the zoom to look closer at both works. Overlay crops the two paintings at the centre. Drag the line to compare.'],
    ['cut','点邮票，拖动方框或四角。方向键可微调，数字键 1 到 3 选局部。','Drag the stamp frame or a corner. Nudge with the arrow keys. Try details 1 to 3.'],
    ['pen','画笺上可以拖动画面。双面笺存为 PNG 时正反相连，原大 PDF 分作两页。','Drag the painting on a card. For two sides, PNG stacks the faces. Actual size PDF gives each a page.'],
    ['mail','改过的画笺自动存进本机信匣。寄景不会代发信件，图票没有邮资效力。','Edits save to this device. Fieldpost never sends mail. Stamps have no postal value.'],
    ['import','换设备、清除应用数据或卸载前先备份。用同一份 JSON 可以和 Mac 及网页合并信匣。','Back up before switching devices, clearing data or uninstalling. The Mac, Android and web editions share one JSON format.']
  ]
  sheet('about',t('关于寄景','About Fieldpost'),`<div class="guide-opening">${bird()}<p>${t('两幅画，一封信。','Two paintings, one letter.')}</p></div>
    <div class="guide-points">${points.map(([sign,zh,english])=>`<div>${ih(sign)}<p>${t(zh,english)}</p></div>`).join('')}</div>
    <p class="fine-print">${t('图像选自大都会、华盛顿国家美术馆、克利夫兰与盖蒂的开放馆藏。署名与使用条款随画列出。','Open images from The Met, the National Gallery of Art in Washington, Cleveland Museum of Art and Getty. See each work for its credit and terms.')}</p>
    <div class="line-list">${menuRow('font-rights',t('字体与许可','Fonts and licences'),'page')}</div>
    <div class="return-line">${button('options',t('设置','Settings'),'back','text-button')}<span>Fieldpost　Android 1.0</span></div>`)
}
function fontRights(){
  const credits=JSON.parse($('#credits').textContent)
  const fonts=[['Source-Han-Serif','Source Han Serif SC','FP Book','adobe-fonts/source-han-serif'],
               ['LxgwWenKai','LXGW WenKai','FP Brush','lxgw/LxgwWenKai'],
               ['Newsreader','Newsreader','Newsreader','productiontype/Newsreader']]
  sheet('rights',t('字体与许可','Fonts and licences'),`<p class="fine-print">${t('如系统缺少相应字体，使用以下字库。前两种字库经裁减并改名。','The following fonts provide fallbacks. The first two are renamed subsets.')}</p>
    ${fonts.map(([key,name,display,url])=>`<details>
      <summary>${h(name)}${display===name?'':' · '+display}</summary>
      <a href="https://github.com/${url}" rel="noopener noreferrer">${name} ↗</a>
      <pre lang="en">${h(credits[key])}</pre>
    </details>`).join('')}
    <div class="return-line">${button('tips',t('关于寄景','About Fieldpost'),'back','text-button')}</div>`)
}
function requestBackup(){
  syncPocket()
  try{
    backupPacket=pocketBytes(pocket)
    takePocket(backupPacket)
  }catch(e){
    backupPacket=null
    if(leaf.open)leaf.close()
    notice(e.message==='capacity'?t('备份超过 32 MiB。','Backup exceeds 32 MiB.'):t('备份未生成。','Could not create a backup.'),'warn')
    return
  }
  const n=pocket.letters.length,m=pocket.marks.length
  const summary=t(`本机有 ${n} 张画笺、${m} 幅收藏。`,
    `This device has ${n} ${n===1?'letter':'letters'} and ${m} ${m===1?'bookmark':'bookmarks'}.`)
  sheet('confirm backup',t('备份信匣？','Back up Letters?'),`<p>${h(summary)}</p>
    <p class="fine-print">${t('JSON 文件含全部信件原文，请妥善保管。','The JSON file includes every letter in plain text. Keep it private.')}</p>
    <div class="sheet-actions">${button('close',t('取消','Cancel'),'','text-button')}
      ${button('save-backup',t('保存备份','Save backup'),'send','primary slim')}</div>`)
}
async function savePocketFile(){
  syncPocket()
  if(!leaf.open||backupPacket===null)return
  const bytes=backupPacket
  backupPacket=null
  try{
    if(pocketBytes(pocket)!==bytes){cancelOldChoice(otherLettersChanged());return}
    leaf.close()
    const name=t('寄景-信匣-','Fieldpost-Letters-')+dayString(calendarInt(new Date()))+'.json'
    if(await downloadFile(new Blob([bytes],{type:'application/json'}),name))
      notice(t('备份已保存','Backup saved'),'send')
    else clearNotice()
  }catch(e){
    notice(e.message==='capacity'?t('备份超过 32 MiB。','Backup exceeds 32 MiB.'):t('备份未生成。','Could not create a backup.'),'warn')
  }
}
function mergeFailure(message){
  incoming=null
  sheet('confirm',t('未能合并','Could not merge'),`<p>${h(message)}</p><div class="sheet-actions">
    ${button('close',t('关闭','Close'),'','text-button')}
    ${button('backup',t('备份信匣','Back up Letters'),'send','primary slim')}</div>`)
}
async function readPocketFile(file){
  if(!file)return
  try{
    if(file.size>capacity)throw Error('capacity')
    if(problem==='moved'||problem==='damaged'){mergeFailure(failureText());return}
    const batch=takePocket(await file.text())
    syncPocket()
    if(problem==='moved'||problem==='damaged'){mergeFailure(failureText());return}
    const merged=combine(pocket,batch)
    pocketBytes(merged)
    const n=merged.letters.length-pocket.letters.length
    const m=merged.marks.length-pocket.marks.length
    const say=t(`新增 ${n} 张画笺，${m} 幅收藏。保留本机的外观、取景和原信。`,
      `Add ${n} ${n===1?'letter':'letters'} and ${m} ${m===1?'bookmark':'bookmarks'}. Keep your local appearance, stamps and existing letters.`)
    incoming=batch
    sheet('confirm',t('合并到信匣？','Merge into Letters?'),`<p>${h(say)}</p>
      <p class="fine-print">${h(file.name)}</p>
      <div class="sheet-actions">${button('close',t('取消','Cancel'),'','text-button')}
      ${button('merge',t('合并','Merge'),'import','primary slim')}</div>`)
  }catch(e){
    mergeFailure(e.message==='capacity'?t('合并后的信匣或备份超过 32 MiB。','The backup or merged file exceeds 32 MiB.'):
      t('请选择寄景导出的 JSON 备份。原信匣已保留。','Select a JSON backup from Fieldpost. Your letters are safe.'))
  }
}
$('#read-pocket').addEventListener('change',e=>{
  const file=e.target.files[0]
  e.target.value=''
  readPocketFile(file)
})
function applyImport(){
  syncPocket()
  if(!incoming)return
  if(problem==='moved'||problem==='damaged'){mergeFailure(failureText());return}
  const original=pocket
  const next=combine(pocket,incoming),n=next.letters.length-original.letters.length
  try{pocketBytes(next)}catch{mergeFailure(t('合并后的信匣超过 32 MiB。','The merged file exceeds 32 MiB.'));return}
  const savedProblem=problem,dirty=pendingStore
  pocket=next
  if(!scheduleSave(true)&&problem!=='private'){
    pocket=original
    const race=problem==='moved'
    const hint=race?failureText():t('没有足够空间。原信匣已保留。','Storage is full. Your original letters are safe.')
    if(!race)problem=savedProblem
    pendingStore=dirty
    if(dirty)scheduleSave()
    mergeFailure(hint)
    return
  }
  leaf.close()
  tray.query='';tray.find=false;tray.scroll=0
  incoming=null
  if(route.kind==='mail'){route.scroll=0;draw(true)}
  else goTab('mail')
  if(problem)notice(failureText(),'warn')
  else notice(t('已合并，新增 '+n+' 张画笺','Merged · '+n+(n===1?' new letter':' new letters')))
}
function globalAction(key,value,btn){
  switch(key){
    case 'skin':
      pocket.skin=value
      scheduleSave()
      draw()
      for(const el of $$('[data-do^="skin:"]',leaf))el.setAttribute('aria-pressed',String(el===btn))
      break
    case 'tips':guide();break
    case 'font-rights':fontRights();break
    case 'backup':requestBackup();break
    case 'save-backup':savePocketFile();break
    case 'load-pocket':$('#read-pocket').click();break
    case 'merge':applyImport();break
    default:return false
  }
  return true
}
document.addEventListener('keydown',e=>{
  if(e.defaultPrevented||e.isComposing||e.keyCode===229||e.altKey)return
  if((e.metaKey||e.ctrlKey)&&e.key.toLowerCase()==='s'){
    e.preventDefault()
    if(!leaf.open&&!e.repeat&&!e.shiftKey){
      if(route.kind==='compose')keepLetter()
      else storeNow()
    }
    return
  }
  if(leaf.open)return
  if(e.metaKey||e.ctrlKey){
    if(e.key.toLowerCase()==='f'&&['home','gallery','mail'].includes(route.kind)){
      e.preventDefault();showSearch(false)
    }
    return
  }
  if(e.target.closest('select,input,textarea,[contenteditable]'))return
  if(e.key==='/'&&['home','gallery','mail'].includes(route.kind)){
    e.preventDefault();showSearch(false)
  }else if(e.key==='?'&&primaryTabs.some(v=>v[0]===route.kind)){
    e.preventDefault();guide()
  }
})
