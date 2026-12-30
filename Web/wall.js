function searchBox(scope,value){
  const books=scope==='gallery'
  const label=books?t('画名、画家、年份','Title, artist or year'):t('搜索画笺','Search letters')
  return `<div class="seek" role="search">
    <label for="find-${scope}">${ih('zoom')}<span class="visually-hidden">${h(label)}</span></label>
    <input data-restore="find-${scope}" type="search" enterkeyhint="search" autocomplete="off" spellcheck="false" aria-label="${h(label)}" placeholder="${h(label)}" id="find-${scope}" value="${h(value)}">
    ${iconBtn('clear-search',t('清除','Clear'),'x','clear',value?'':'hidden')}
  </div>`
}
function gallery(){
  const categories=[['全部','All'],...groups]
  return `<main class="wall measure" data-scroll>
    <section class="exhibit-title">
      ${heading(t('画集','Collection'),searchArt().length)}
      ${searchBox('gallery',wall.query)}
      <div class="wall-tools">
        ${button('bookmarked',t('已收藏','Saved'),wall.saved?'saved':'mark','text-button',selected(wall.saved,definition(t('只看收藏','Show bookmarks only'))))}
        ${iconBtn('density',wall.dense?t('大图','Larger images'):t('小图','Smaller images'),wall.dense?'tiles':'squares','',selected(wall.dense))}
      </div>
      <div class="groups" role="group" aria-label="${t('主题','Themes')}">
        ${categories.map((v,i)=>button('group:'+i,pick(v),'','category',selected(wall.group===(i?v[0]:'')))).join('')}
      </div>
    </section>
    ${recovery()}
    <section class="hanging${wall.dense?' dense':''}" aria-label="${t('画作','Paintings')}"></section>
  </main>`
}
function emptyState(icon,title,action,cta){
  return `<div class="empty-state">${ih(icon)}<h2>${h(title)}</h2>${button(action,cta,'','primary slim')}</div>`
}
// The last painting can change the best break several rows earlier. Minimise squared
// variations in row height, with an extra cost for an unreadably narrow caption.
function arrangeWall(list,total,gap,goal,minWidth) {
  const size=list.length
  const cost=Array(size+1).fill(Infinity),cuts=[]
  cost[size]=0
  for(let k=size-1;k>=0;k--){
    let sum=0,minimum=Infinity
    for(let j=k;j<Math.min(k+7,size);j++){
      const p=ratio(list[j])
      minimum=Math.min(minimum,p)
      sum+=p
      const h=(total-gap*(j-k))/sum
      if(h<Math.min(50,total/6))break
      const tail=j===size-1
      const target=tail?Math.min(h,goal*1.27):h
      const penalty=6*Math.log(target/goal)**2+10*Math.max(0,(minWidth-target*minimum)/minWidth)**2
      const ends=tail&&k>0?Math.max(0,1-target/h)*(j===k?1.58:.71):0
      const price=cost[j+1]+penalty+ends+.53
      if(price<cost[k]){cost[k]=price;cuts[k]=[j+1,target]}
    }
  }
  const rows=[]
  for(let i=0;i<size;){
    const [end,height]=cuts[i]??[i+1,total/ratio(list[i])]
    rows.push({items:list.slice(i,end),height})
    i=end
  }
  return rows
}
function wallEntry(a,width,height){
  const label=pick(a.name),by=byline(a,pocket.locale)
  const small=width<164,thin=width<125
  const id='study:'+a.number
  const desc=label+' · '+by
  const miniature=width*(devicePixelRatio||1)<=680||width<=355
  return `<article class="painting-entry${small?' narrow':''}${thin?' thin':''}" style="width:${width}px">
    <button class="go-art" data-do="${id}" ${definition(desc,desc)} aria-describedby="about-${a.number}">
      ${plate(a,a.recto,miniature,'','',true)}
    </button>
    <span class="visually-hidden" id="about-${a.number}">${h(pick(a.alt))}</span>
    <div class="inscription">
      <button class="plaque" aria-hidden="true" tabindex="-1" data-do="${id}" title="${h(desc)}">
        <span>${h(label)}</span>${wall.dense?'':'<small>'+h(by)+'</small>'}
      </button>
      ${bookmark(a)}
    </div>
  </article>`
}
function refreshGallery(top=false){
  const section=$('.hanging')
  if(!section)return
  const w=section.clientWidth,dense=wall.dense
  if(w<=0)return
  const u=pocket.largerLabels?1.18:1
  const thin=w<598
  const gap=thin?(dense?11:17):clamp(w*(dense?.016:.026),16,49)
  const goal=thin?clamp(w/(dense?2.94:1.87),dense?98:148,dense?150:234):(dense?clamp(w/6.4,144,317):clamp(w/4.08,201,440))
  const lineLimit=thin?(dense?78:108):(dense?111:173)
  const list=searchArt()
  $('.section-title sup').textContent=list.length
  if(!list.length) {
    section.innerHTML=wall.saved&&!pocket.marks.length?
      emptyState('mark',t('还没有收藏','No bookmarks yet'),'clear-filters',t('回到画集','See all paintings')):
      emptyState('zoom',t('没找到画作','No paintings found'),'clear-filters',t('清除筛选','Clear filters'))
  }else{
    const rows=arrangeWall(list,w,gap,goal,lineLimit*u)
    section.style.setProperty('--pitch',gap+'px')
    section.innerHTML=rows.map(row=>`<div class="hanging-row">${row.items.map(a=>wallEntry(a,row.height*ratio(a),row.height)).join('')}</div>`).join('')
  }
  if(top)$('.wall').scrollTop=0
}
function connectSearch(what,changed){
  const input=$('.seek input')
  if(!input)return
  const state=what==='gallery'?wall:tray
  let typing=false
  function update(){
    if(typing)return
    state.query=input.value
    $('.seek .clear').hidden=!input.value.length
    changed(true)
    const count=what==='gallery'?searchArt().length:searchLetters().length
    live.textContent=count+t(what==='gallery'?' 幅画':' 张画笺',what==='gallery'?' paintings':' letters')
  }
  input.addEventListener('input',update)
  input.addEventListener('compositionstart',()=>typing=true)
  input.addEventListener('compositionend',()=>{typing=false;update()})
  input.addEventListener('keydown',e=>{
    if(e.isComposing||e.keyCode===229)return
    if(e.key==='Escape'){
      e.preventDefault()
      if(input.value){input.value='';update()}
      else if(isMobile()){state.find=false;draw(false)}
      else input.blur()
    }else if(e.key==='Enter'){
      e.preventDefault()
      const match=what==='gallery'?searchArt()[0]:searchLetters()[0]
      if(!match)return
      if(what==='gallery')openWork(match.number)
      else editCard(match)
    }
  })
}
function showSearch(paintings=false){
  const current=route.kind==='mail'&&pocket.letters.length&&!paintings
  const state=current?tray:wall
  state.find=true
  if(!current&&route.kind!=='gallery'){
    wall.group='';wall.saved=false;wall.query='';wall.scroll=0
    go({...tabOf('gallery'),autofocus:true},true)
  }else {
    const main=$('main')
    main.classList.add('searching')
    if(isMobile())$('.search-tool').outerHTML=searchTool()
    main.scrollTop=0
    noScroll($('.seek input'))
  }
}
function startGallery(){
  const root=$('.wall')
  root.classList.toggle('searching',!!(wall.query||wall.find))
  let width=0
  measure(root,w=>{if(Math.abs(w-width)>=1){width=w;refreshGallery()}})
  connectSearch('gallery',refreshGallery)
  if(wall.group){
    const chosen=$('.category[aria-pressed="true"]')
    if(chosen)chosen.parentElement.scrollLeft=Math.max(0,chosen.offsetLeft-chosen.parentElement.clientWidth*.52)
  }
}
function wallAction(key,parameter,btn){
  switch(key){
    case 'clear-search':{
      const input=$('.seek input')
      if(!input)break
      input.value='';input.dispatchEvent(new Event('input'))
      noScroll(input)
      break
    }
    case 'dismiss-search':{
      const state=route.kind==='gallery'?wall:tray
      state.find=false
      state.query=''
      draw(false)
      $('.search-tool')?.focus({preventScroll:true})
      break
    }
    case 'clear-filters':
      wall.group=wall.query=''
      wall.saved=wall.find=false
      draw(false)
      break
    case 'group':
      wall.group=+parameter?groups[+parameter-1][0]:''
      $$('.category').forEach(b=>b.setAttribute('aria-pressed',String(b===btn)))
      refreshGallery(true)
      break
    case 'density':
      wall.dense=!wall.dense
      draw(false)
      break
    case 'bookmarked':
      wall.saved=!wall.saved
      draw(false)
      $('.wall').scrollTop=0
      break
    default:return false
  }
  return true
}
