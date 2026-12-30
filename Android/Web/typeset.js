// Print geometry is expressed in tenths of a millimetre. One card has one
// geometry, whether being written, read, printed or laid out on the A4 sheet.
const cardSizes={
  letter:{w:1480,h:1050,well:roundBox(52,52,662,855),writing:roundBox(793,334,608,516),seal:[1299,177,184,5.35]},
  portrait:{w:1050,h:1480,well:roundBox(0,0,1050,739),writing:roundBox(79,905,889,416),seal:[856,745,189,6.75]},
  postcard:{w:1480,h:1050,well:roundBox(0,0,1480,1050),writing:roundBox(86,96,630,764),seal:[1284,207,210,4.82]}
}
const hasHan=s=>/[\u3400-\u9fff\u{20000}-\u{323af}]/u.test(s)
const cjk=s=>/[\u2e80-\u9fff\uf900-\ufaff\uff01-\uffee\u{20000}-\u{323af}]/u.test(s)
const personalLines=l=>[l.to.trim(),l.message.trim()?l.message.replace(/^[\r\n\f\v\u0085\u2028\u2029]+|[\r\n\f\v\u0085\u2028\u2029]+$/g,''):'',l.from.trim()]
const letterText=l=>personalLines(l).map(s=>s.replace(/\r\n?|[\f\v\u0085\u2028\u2029]/g,'\n').replaceAll('\t','    '))
function paperPosition(l){
  const a=catalogue.get(l.painting)
  return l.focus||{x:a.centre[0],y:a.centre[1],zoom:1}
}
function paperWindow(r,b,f) {
  const z=clamp(f.zoom,1,4),ww=Math.min(r.w,r.h*aspect(b))/z,hh=ww/aspect(b)
  return roundBox(clamp(r.x+r.w*f.x-ww/2,r.x,r.x+r.w-ww),clamp(r.y+r.h*f.y-hh/2,r.y,r.y+r.h-hh),ww,hh)
}
function placement(l){
  const a=catalogue.get(l.painting),s=cardSizes[l.format],frame=s.well,r=a.recto
  if(l.fitted){
    const c=contained(r,frame.w,frame.h)
    return {target:roundBox(frame.x+c.x,frame.y+c.y,c.w,c.h),source:r}
  }
  return {target:frame,source:paperWindow(r,frame,paperPosition(l))}
}
function centreOf(r,sub,zoom){return {x:(sub.x-r.x+sub.w/2)/r.w,y:(sub.y-r.y+sub.h/2)/r.h,zoom}}
function panPosition(l,f,dx,dy){
  const frame=cardSizes[l.format].well,r=catalogue.get(l.painting).recto
  const first=paperWindow(r,frame,f),p=centreOf(r,first,f.zoom)
  p.x-=dx*first.w/(frame.w*r.w)
  p.y-=dy*first.h/(frame.h*r.h)
  return centreOf(r,paperWindow(r,frame,p),f.zoom)
}
const renderer=document.createElement('canvas').getContext('2d')
const familyTokens={song:'--song',black:'--song',roman:'--roman',italic:'--roman',brush:'--kai'}
const fontLists=Object.fromEntries(Object.entries(familyTokens).map(([name,token])=>[name,getComputedStyle(root).getPropertyValue(token).trim()]))
const printedFace=(name,size)=> (name==='italic'?'italic ':name==='black'?'800 ':'')+size+'px '+fontLists[name]
let typesReady
function loadType(){
  if(typesReady)return typesReady
  return typesReady=Promise.all([
    ['40px Newsreader','Fieldpost'],['italic 40px Newsreader','A distant shore'],
    ['40px "FP Book"','寄景'],['40px "FP Brush"','收信']
  ].map(([font,text])=>document.fonts.load(font,text))).then(()=>document.fonts.ready).catch(()=>document.fonts.ready)
}
const segmenter=typeof Intl.Segmenter==='function'?new Intl.Segmenter('zh',{granularity:'grapheme'}):null
function composed(text){
  if(segmenter)return Array.from(segmenter.segment(text),s=>s.segment)
  const answer=[]
  for(const ch of text){
    if(answer.length&&(/[\p{M}\u200d\ufe0f\u{1f3fb}-\u{1f3ff}]/u.test(ch)||answer.at(-1).endsWith('\u200d')))answer[answer.length-1]+=ch
    else answer.push(ch)
  }
  return answer
}
const spacing='letterSpacing' in renderer
function useFace(c,name,size,track=0){
  c.font=printedFace(name,size)
  if(spacing)c.letterSpacing=track+'px'
  if('fontKerning' in c)c.fontKerning='normal'
}
function printWidth(text,name,size,track=0){
  if(!text)return 0
  useFace(renderer,name,size,track)
  return renderer.measureText(text).width
}
const closing='，、。！？：；）》】」』”’〉〕％…︒︐︑!?.,:;)]}»'
const opening='（「『“‘《〈〔【([{«'
const wordJoiner=ch=>/[\p{L}\p{M}\p{N}'’\u2011\u00a0]/u.test(ch)&&!cjk(ch)
function wordEdge(row,index){
  if(index===row.length)return true
  const l=row[index-1],r=row[index]
  if(closing.includes(r)||opening.includes(l))return false
  if(l==='\u00a0'||r==='\u00a0')return false
  if(wordJoiner(l)&&wordJoiner(r))return false
  if((r==='.'||r===',')&&/\d/.test(l))return false
  return true
}
// Cut at a legal grapheme boundary. Whole Latin words travel together unless
// there is no line wide enough. A closing mark cannot begin a continuation.
function splitRows(paragraphs,name,size,track,maxWidth,limit){
  const result=[]
  for(const chars of paragraphs){
    if(result.length>=limit)return null
    if(!chars.length){result.push('');continue}
    let from=0
    while(from<chars.length){
      if(result.length>=limit)return null
      let start=from,end=Math.min(chars.length,from+128)+1
      const fits=k=>printWidth(chars.slice(from,k).join('').trimEnd(),name,size,track)<=maxWidth-1.15
      while(start+1<end){
        const probe=Math.floor((start+end)/2)
        if(fits(probe))start=probe
        else end=probe
      }
      if(start===from)return null
      let stop=start
      while(stop>from&&!wordEdge(chars,stop))stop--
      if(stop===from){
        stop=start
        while(stop>from&&stop<chars.length&&(closing.includes(chars[stop])||opening.includes(chars[stop-1])))stop--
        if(stop===from)return null
      }
      const value=chars.slice(from,stop).join('')
      result.push(from===0?value.trimEnd():value.trim())
      from=stop
      while(from<chars.length&&/[ \t]/.test(chars[from]))from++
    }
  }
  return result
}
function horizontal(l,paras,p,b,latin,lineLimit){
  const rows=[]
  let y=0
  for(let i=0;i<paras.length;i++){
    const block=paras[i]
    if(!block)continue
    const personal=i!==1,english=!block.hasHan
    const family=english?(personal||l.script==='brush'?'italic':'roman'):(l.script==='brush'?'brush':'song')
    const size=p*(personal?(english?.98:.89):1)*(english&&!latin?1.095:1)
    const track=size*(english?-.004:.044),pitch=size*(english?1.38:1.67)
    const pieces=splitRows(block.paragraphs,family,size,track,b.w-7,i===1?lineLimit:5)
    if(!pieces)return null
    if(y>0)y+=p*(i===2?.81:.55)
    for(const text of pieces){
      rows.push({text,family,size,track,x:i===2?b.x+b.w-4:b.x+3,y:y+pitch/2,align:i===2?1:0,ink:i===0?2:1})
      y+=pitch
      if(y>b.h+.001)return null
    }
  }
  const offset=b.y+(b.h-y)*.477
  for(const run of rows)run.y+=offset
  return rows
}
const marksUp={'，':'︐','、':'︑','。':'︒','！':'︕','？':'︖','：':'︓','；':'︔','…':'︙','「':'﹁','」':'﹂',
  '『':'﹃','』':'﹄','“':'﹁','”':'﹂','（':'︵','）':'︶','《':'︽','》':'︾','〈':'︿','〉':'﹀','—':'︱'}
const romanCluster=s=>/^[\u0021-\u007e\u00c0-\u024f\u1e00-\u1eff\ua720-\ua7ff\uab30-\uab6f]/u.test(s)
function atoms(chars,size){
  let word=''
  const row=[]
  function sendWord(){
    if(word)row.push({text:word,length:printWidth(word,'roman',size)+.16*size,side:true})
    word=''
  }
  for(const [i,s] of chars.entries()){
    const joint='‘’‐‑–'.includes(s)&&word&&i+1<chars.length&&romanCluster(chars[i+1])
    if(joint||romanCluster(s)){word+=s;continue}
    sendWord()
    const close=closing.includes(s),open=opening.includes(s)
    row.push({text:marksUp[s]||s,length:(/^\s+$/u.test(s)?.52:close?.87:1.11)*size,open,close})
  }
  sendWord()
  return row
}
function arrangeColumns(letters,height,size){
  const count=letters.length
  if(count===0)return [[]]
  if(count>415)return null
  const cost=Array(count+1).fill(Infinity),after=[]
  cost[count]=0
  for(let i=count-1;i>=0;i--){
    let len=0
    for(let j=i;j<count;j++){
      len+=letters[j].length
      if(len>height)break
      const next=j+1
      if(next<count&&(letters[next].close||letters[j].open))continue
      const orphan=(i>0||next<count)&&len<size*2.45
      const rag=((height-len)/height)**2*10
      const price=cost[next]+3.5+rag+(orphan?8:0)+(letters[j].close&&next<count?-.61:0)
      if(price<cost[i]){cost[i]=price;after[i]=next}
    }
  }
  if(!isFinite(cost[0]))return null
  const lines=[]
  for(let i=0;i<count;i=after[i])lines.push(letters.slice(i,after[i]))
  return lines
}
function columns(paras,p,b,whole){
  const runs=[]
  let span=0
  for(const [i,part] of paras.entries()){
    if(!part)continue
    const size=i===1?p:p*.89,step=size*1.66
    if(span)span+=p*.34
    for(const row of part.paragraphs){
      if(whole&&atoms(row,p).reduce((q,r)=>q+r.length,0)>b.h)return null
      const lines=arrangeColumns(atoms(row,size),b.h,size)
      if(!lines)return null
      for(const line of lines){
        const x=-(span+step/2)
        let y=i===2?b.y+b.h-line.reduce((h,a)=>h+a.length,0):b.y
        for(const a of line){
          runs.push({text:a.text,family:a.side?'roman':'brush',size,track:0,x,y:y+a.length/2,
                     align:.5,turn:a.side?90:0,ink:i===0?2:1})
          y+=a.length
        }
        span+=step
        if(span>b.w)return null
      }
    }
  }
  const spread=clamp((b.w-p)/Math.max(1,span),1,1.31)
  for(const run of runs)run.x=b.x+b.w/2+(run.x+span/2)*spread
  return runs
}
function handwriting(l){
  const a=catalogue.get(l.painting),b=cardSizes[l.format].writing
  const vertical=l.script==='columns'
  const texts=letterText(l)
  const empty={fits:true,size:0,runs:[]}
  if(texts.every(s=>!s))return empty
  if(texts.reduce((n,s)=>n+s.length,0)>3000)return {...empty,fits:false}
  const paras=texts.map(s=>!s?null:{hasHan:hasHan(s),paragraphs:s.split('\n').map(composed)})
  const latin=l.lang===1&&!paras.some(p=>p?.hasHan)
  const top=vertical?51:latin?55:l.script==='brush'?49:45
  const low=latin?34:31
  const preset=l.message===seed(a,l.lang)
  const candidates=[paras]
  // Preserve a writer's own words and line endings. Only a verbatim suggested
  // message has a second, hand-set reading for a shallow or narrow writing area.
  if(preset&&vertical===(l.lang===0)){
    const short=pageOf(a).narrowFolio?.[(a.number-1)%2][l.lang]
    if(short&&short!==texts[1]){
      candidates.push([paras[0],{hasHan:hasHan(short),paragraphs:short.split('\n').map(composed)},paras[2]])
    }
  }
  if(vertical||preset){
    let choice=null
    for(const copy of candidates){
      const limit=copy[1]?.paragraphs.length||0
      for(let pt=top;pt>=(vertical?36:low);pt--){
        const rows=vertical?columns(copy,pt,b,true):horizontal(l,copy,pt,b,latin,limit)
        if(rows){
          if(!choice||pt>choice.size+2)choice={fits:true,size:pt,runs:rows}
          break
        }
      }
      if(choice&&(vertical||choice.size>=39))return choice
    }
    if(choice)return choice
  }
  for(let pt=top;pt>=low;pt--){
    const rows=vertical?columns(paras,pt,b,false):horizontal(l,paras,pt,b,latin,21)
    if(rows)return {fits:true,size:pt,runs:rows}
  }
  return {...empty,fits:false}
}
function fitProblem(l){
  // Only blame a particular field if that field on its own cannot fit.
  const empty={...l,to:'',message:'',from:''}
  const bad=['to','message','from'].filter(k=>l[k].trim()&&!handwriting({...empty,[k]:l[k]}).fits)
  let text=t('这些字合在一起超出纸面，请缩短。','These lines together exceed the space on the card.')
  if(bad.length===1){
    if(bad[0]==='to')text=t('称呼太长，可以挪几句到寄语里。','Shorten the greeting or move part into the message.')
    if(bad[0]==='from')text=t('署名较长，请缩短后再导出。','Shorten the signature before export.')
    if(bad[0]==='message')text=letterText(l)[1].split('\n').length>8?
      t('寄语行数太多，请少分几行。','Remove a few line breaks in the message.'):
      t('寄语超出纸面，缩短后可以导出。','Shorten the message to fit this card.')
  }else if(bad.length){
    const labels={to:t('称呼','To'),message:t('寄语','Message'),from:t('署名','From')}
    const names=bad.map(k=>labels[k]).join(t('、',', '))
    text=t('请缩短'+names+'。','Shorten these fields — '+names+'.')
  }
  if(l.script==='columns')text+=t('也可试试横排。',' Try horizontal type as well.')
  return {fields:bad,text}
}
const needsSpace=l=>fitProblem(l).text
