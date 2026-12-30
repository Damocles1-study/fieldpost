// One plate for preview and export. The paper and the artwork are opaque,
// but a loose stamp keeps the negative space in the perforations transparent.
const paperDie=new Path2D(cutEdge),swallowDie=new Path2D(birdPath)
function paperCanvas(w,h){
  const canvas=document.createElement('canvas')
  canvas.width=Math.round(w);canvas.height=Math.round(h)
  return canvas
}
function brushOf(canvas,alpha=false){
  const ctx=canvas.getContext('2d',{alpha,colorSpace:'srgb'})
  if(!ctx)throw Error('canvas')
  ctx.imageSmoothingEnabled=true
  ctx.imageSmoothingQuality='high'
  return ctx
}
function putLetter(c,ink,text,name,size,track,x,y,align=0,turn=0){
  if(!text)return
  c.save()
  c.translate(x,y)
  if(turn)c.rotate(turn*Math.PI/180)
  c.fillStyle=ink
  useFace(c,name,size,track)
  c.direction='ltr'
  c.textAlign=align===0?'left':align===1?'right':'center'
  c.textBaseline='middle'
  c.fillText(text,0,0)
  c.restore()
}
function inkName(c,ink,text,name,size,space,x,y,width,align=0){
  if(!text)return
  const ratio=Math.min(1,width/Math.max(1,printWidth(text,name,size,space)))
  putLetter(c,ink,text,name,size*ratio,space*ratio,x,y,align)
}
function transfer(c,a,img,r,b){
  const xx=img.naturalWidth/a.width,yy=img.naturalHeight/a.height
  c.drawImage(img,r.x*xx,r.y*yy,r.w*xx,r.h*yy,b.x,b.y,b.w,b.h)
}
function inkTicket(c,a,m,img,shadow){
  if(shadow){
    c.save()
    c.translate(2.7,3.5)
    c.fillStyle='#2E211324'
    c.fill(paperDie)
    c.restore()
  }
  c.fillStyle='#FFFDF4'
  c.fill(paperDie)
  transfer(c,a,img,cutSquare(a,m),roundBox(19.4,19.2,161.2,161.2))
  const black='#232B25'
  inkName(c,black,'FIELDPOST','roman',16,1.4,19.4,201.5,113)
  inkName(c,black,'No.','italic',11.6,0,155,202.5,21,1)
  inkName(c,black,n2(a.number),'roman',23,0,180,200.5,24,1)
}
function postmark(c,l,a,img,inks,form){
  const [x,y,w,angle]=form.seal
  c.save()
  c.translate(x,y)
  c.rotate(angle*Math.PI/180)
  c.scale(w/200,w/200)
  c.translate(-100,-117.5)
  inkTicket(c,a,l.piece,img,true)
  c.restore()
  c.save()
  const dark=l.stock==='night',ink=dark?inks[1]:'#242B26'
  c.translate(x-(dark?.756:.634)*w,y+.105*w)
  c.scale(w/200,w/200)
  c.rotate(-Math.PI*.069)
  c.globalAlpha=.78
  c.strokeStyle=ink
  for(const [r,s] of [[69,1.74],[63,.94]]){
    c.beginPath()
    c.arc(0,0,r,0,2*Math.PI)
    c.lineWidth=s
    c.stroke()
  }
  const n=l.format==='portrait'?2:3,start=-68.9-n*48.7
  c.beginPath()
  for(let i=0;i<4;i++){
    const y0=-16+i*10.7
    c.moveTo(start,y0)
    for(let j=0;j<n;j++){
      const x0=start+j*48.7
      c.bezierCurveTo(x0+17,y0-14,x0+31,y0+14,x0+48.7,y0)
    }
  }
  c.lineWidth=1.57;c.stroke()
  c.beginPath()
  for(const yy of [-25,25]){c.moveTo(-58,yy);c.lineTo(58,yy)}
  c.lineWidth=1.16;c.stroke()
  putLetter(c,ink,'寄 景','black',17,2.7,0,-41,.5)
  putLetter(c,ink,a.year,'roman',a.year.length<=5?31:a.year.length<8?25:20.5,.56,0,0,.5)
  putLetter(c,ink,'FIELDPOST','roman',11.9,1.17,0,41,.5)
  c.restore()
}
function impression(l,img,layout=handwriting(l)){
  const a=catalogue.get(l.painting),form=cardSizes[l.format]
  const inks=stock[l.stock].slice(0,4).map(hex=>'#'+hex)
  const latin=l.lang===1
  const box=placement(l)
  const pages=l.format==='postcard'?2:1
  const name=latin?'roman':'song',hand=latin?'italic':'song'
  const label=a.name[l.lang],artist=byline(a,l.lang),posted=dateLine(l)
  function draw(c,back=false){
    c.save()
    c.beginPath();c.rect(0,0,form.w,form.h);c.clip()
    c.fillStyle=inks[0]
    c.fillRect(0,0,form.w,form.h)
    if(pages===1||!back)transfer(c,a,img,box.source,box.target)
    if(pages===2&&!back){c.restore();return}
    function birdAt(x,y,w){
      c.save();c.translate(x,y);c.scale(w/54,w/54)
      c.fillStyle=inks[2];c.fill(swallowDie);c.restore()
    }
    switch(l.format){
      case 'letter':
        inkName(c,inks[1],label,name,latin?30:26,latin?.05:1.38,53,948,654)
        inkName(c,inks[3],artist,hand,latin?25:21,latin?.31:.8,53,990,652)
        birdAt(793,942,56)
        inkName(c,inks[3],posted,hand,latin?30:24,latin?.23:.7,1397,961,511,1)
        break
      case 'portrait':
        inkName(c,inks[1],label,name,latin?30:27,latin?.05:1.4,77,791,450)
        inkName(c,inks[3],artist,hand,latin?25:22,.57,77,835,450)
        birdAt(78,1376,58)
        inkName(c,inks[3],posted,hand,latin?30:24,.47,966,1398,570,1)
        break
      case 'postcard':
        c.save();c.globalAlpha=.4;c.strokeStyle=inks[3];c.lineWidth=1.3
        c.beginPath();c.moveTo(792,81);c.lineTo(792,966);c.stroke();c.restore()
        birdAt(85,920,60)
        inkName(c,inks[3],posted,hand,latin?30:24,.5,710,945,526,1)
        inkName(c,inks[1],label,name,latin?38:33,.2,878,702,511)
        inkName(c,inks[3],artist,hand,latin?32:25,.27,878,765,511)
        inkName(c,inks[3],a.museum[l.lang],name,latin?23.5:22,.41,878,894,513)
        inkName(c,inks[3],a.numberInCollection,'roman',23.5,1.13,878,937,490)
        break
    }
    if(layout.fits)for(const r of layout.runs)putLetter(c,inks[r.ink],r.text,r.family,r.size,r.track,r.x,r.y,r.align,r.turn)
    postmark(c,l,a,img,inks,form)
    c.restore()
  }
  function proof(canvas,side=false,scale=1){
    const count=side===null?pages:1
    const width=Math.round(form.w*scale),height=Math.round(form.h*scale)
    if(canvas.width!==width)canvas.width=width
    if(canvas.height!==height*count)canvas.height=height*count
    const c=brushOf(canvas)
    c.setTransform(width/form.w,0,0,height/form.h,0,0)
    for(let j=0;j<count;j++){
      draw(c,side===null?j===1:side)
      c.translate(0,form.h)
    }
  }
  return {a,form,latin,pages,layout,draw,proof,box}
}
const describeArt=a=>[a.museum[1],a.numberInCollection,a.credit,a.license,a.source].filter(Boolean).join(' · ')
function toBytes(canvas,type='image/png',quality=1){
  return new Promise((resolve,reject)=>canvas.toBlob(value=>value?resolve(value):reject(Error('render')),type,quality))
}
// A PNG writer for the ancillary chunks. Never load an external data parser
// or send the user's letter anywhere. IDAT stays byte for byte as drawn.
const word32=x=>new Uint8Array([x>>>24,(x>>>16)&255,(x>>>8)&255,x&255])
function pngPart(name,data){
  const kind=encodeText(name)
  let crc=0xffffffff
  for(const bytes of [kind,data])for(const b of bytes){
    crc^=b
    for(let k=0;k<8;k++)crc=crc&1?(crc>>>1)^0xedb88320:crc>>>1
  }
  return [word32(data.length),kind,data,word32(~crc)]
}
async function makePNG(canvas,dpi,a){
  const blob=await toBytes(canvas)
  const bytes=new Uint8Array(await blob.arrayBuffer()),view=new DataView(bytes.buffer)
  if(view.getUint32(0)!==0x89504e47)throw Error('png')
  const pixels=Math.round(dpi/.0254),parts=[bytes.subarray(0,8)]
  for(let pos=8;pos+12<=bytes.length;){
    const end=pos+12+view.getUint32(pos)
    if(end>bytes.length)throw Error('png')
    const kind=String.fromCharCode(...bytes.subarray(pos+4,pos+8))
    if(kind!=='pHYs')parts.push(bytes.subarray(pos,end))
    if(kind==='IHDR'){
      parts.push(...pngPart('pHYs',new Uint8Array([...word32(pixels),...word32(pixels),1])))
      const info={Title:a.title,Author:a.artist[1],Description:describeArt(a),Software:'Fieldpost'}
      for(const [key,value] of Object.entries(info))parts.push(...pngPart('iTXt',encodeText(key+'\0\0\0\0\0'+value)))
    }
    pos=end
  }
  return new Blob(parts,{type:'image/png'})
}
// Tiny self-contained PDF writer. A card is a single 508 dpi plate, so a
// print shop does not need the fonts. Registration marks stay vector paths.
function pdfText(s){
  let out='<FEFF'
  for(let i=0;i<s.length;i++)out+=s.charCodeAt(i).toString(16).padStart(4,'0')
  return out+'>'
}
const fixed=n=>Number(n.toFixed(5))
function paperMill(){
  const objects=[]
  const one=(...segments)=>objects.push(new Blob(segments))
  const addStream=(data,fields='')=>one('<< '+fields+' /Length '+data.size+' >>\nstream\n',data,'\nendstream')
  const image=async canvas=>{
    const bytes=await toBytes(canvas,'image/jpeg',.975)
    if(bytes.type!=='image/jpeg')throw Error('jpeg')
    return addStream(bytes,`/Type /XObject /Subtype /Image /Width ${canvas.width} /Height ${canvas.height} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode`)
  }
  const pages=one(''),root=one(`<< /Type /Catalog /Pages ${pages} 0 R >>`),ids=[]
  function page(w,h,list,drawing){
    const show=addStream(new Blob([drawing]))
    const names=list.map((id,i)=>`/P${i} ${id} 0 R`).join(' ')
    const at=one(`<< /Type /Page /Parent ${pages} 0 R /MediaBox [0 0 ${fixed(w)} ${fixed(h)}] /Resources << /XObject << ${names} >> >> /Contents ${show} 0 R >>`)
    ids.push(at)
  }
  function end(a){
    const title='Fieldpost · '+a.artist[1]+' · '+a.title
    const info=one(`<< /Title ${pdfText(title)} /Creator ${pdfText('寄景 Fieldpost')} /Subject ${pdfText(describeArt(a))} >>`)
    objects[pages-1]=new Blob([`<< /Type /Pages /Count ${ids.length} /Kids [${ids.map(id=>id+' 0 R').join(' ')}] >>`])
    const header=new Blob(['%PDF-1.4\n%',new Uint8Array([254,255,254,255,10])])
    const data=[header],offset=['0000000000 65535 f \n']
    let length=header.size
    for(const [k,bytes] of objects.entries()){
      const obj=new Blob([String(k+1)+' 0 obj\n',bytes,'\nendobj\n'])
      data.push(obj)
      offset.push(String(length).padStart(10,'0')+' 00000 n \n')
      length+=obj.size
    }
    data.push(`xref\n0 ${offset.length}\n${offset.join('')}trailer\n<< /Size ${offset.length} /Root ${root} 0 R /Info ${info} 0 R >>\nstartxref\n${length}\n%%EOF\n`)
    return new Blob(data,{type:'application/pdf'})
  }
  return {image,page,end}
}
async function cardPDF(layout,cut){
  const doc=paperMill(),s=72/254,{form:f,a,pages:n,latin}=layout
  const W=cut?2100:f.w,H=cut?2970:f.h
  const ids=[],canvas=paperCanvas(1,1)
  for(let i=0;i<n;i++){
    layout.proof(canvas,i===1,2)
    ids.push(await doc.image(canvas))
  }
  const begin=`q ${s} 0 0 ${s} 0 0 cm\n`
  const put=(k,x,y,w,h)=>`q ${w} 0 0 ${h} ${x} ${H-y-h} cm /P${k} Do Q\n`
  if(!cut){
    for(const id of ids)doc.page(s*W,s*H,[id],begin+put(0,0,0,W,H)+'Q\n')
  }else{
    const x=(W-f.w)/2,y=(H-f.h*n)/2,bottom=y+n*f.h
    let drawing=begin
    for(let i=0;i<n;i++)drawing+=put(i,x,y+i*f.h,f.w,f.h)
    drawing+='.275 .285 .26 RG .85 w\n'
    const line=(x1,y1,x2,y2)=>`${x1} ${H-y1} m ${x2} ${H-y2} l S\n`
    for(const i of [-1,1])for(const j of [-1,1]){
      const u=i>0?x+f.w:x,v=j>0?bottom:y
      drawing+=line(u+i*15,v,u+i*73,v)+line(u,v+j*15,u,v+j*73)
    }
    if(n===2){
      drawing+='[7 5] 0 d\n'
      for(const i of [-1,1]){
        const u=i>0?x+f.w:x
        drawing+=line(u+i*15,H/2,u+i*73,H/2)
      }
      drawing+='[] 0 d\n'
    }
    const dimensions=`${f.w/10} × ${f.h/10} mm`
    const hint=latin?'Print at actual size     '+dimensions+(n===2?'     Fold at the dashes, with both sides facing out':''):
      '按原大打印　'+dimensions+(n===2?'　依虚线对折，图文朝外':'')
    const credit=a.artist[1]+'   ·   '+a.museum[1]+'   ·   '+a.numberInCollection
    canvas.width=2*f.w;canvas.height=136
    const ctx=brushOf(canvas)
    ctx.scale(2,2)
    for(const [text,family,size,space,top] of [[hint,latin?'roman':'song',31,1.05,y-145],[credit,'roman',23,.26,bottom+146]]){
      ctx.fillStyle='#FFFFFF';ctx.fillRect(0,0,f.w,68)
      inkName(ctx,'#414138',text,family,size,space,0,34,f.w)
      ids.push(await doc.image(canvas))
      drawing+=put(ids.length-1,x,top-34,f.w,68)
    }
    doc.page(s*W,s*H,ids,drawing+'Q\n')
  }
  canvas.width=canvas.height=1
  return doc.end(a)
}
async function makeCard(l,how){
  const a=catalogue.get(l.painting)
  const [img]=await Promise.all([loaded(a),loadType()])
  const layout=impression(l,img)
  if(!layout.layout.fits)throw Error('writing')
  if(how!=='png')return cardPDF(layout,how==='sheet')
  const canvas=paperCanvas(1,1)
  layout.proof(canvas,null,2)
  const blob=await makePNG(canvas,508,a)
  canvas.width=canvas.height=1
  return blob
}
async function makeStamp(a,m){
  const [img]=await Promise.all([loaded(a),loadType()])
  const canvas=paperCanvas(1200,1410)
  const c=brushOf(canvas,true)
  c.scale(6,6);inkTicket(c,a,m,img,false)
  const blob=await makePNG(canvas,300,a)
  canvas.width=canvas.height=1
  return blob
}
let preparing=false
function downloadFile(blob,name){
  const url=URL.createObjectURL(blob)
  const a=document.createElement('a')
  a.href=url
  a.download=name
  a.rel='noopener'
  a.target='_blank'
  a.hidden=true
  document.body.append(a)
  a.click()
  a.remove()
  setTimeout(()=>URL.revokeObjectURL(url),90000)
}
async function offerDownload(file,make,after=null){
  if(preparing)return
  preparing=true
  if(leaf.open)leaf.close()
  const at=route
  app.setAttribute('aria-busy','true')
  const wait=setTimeout(()=>notice(t('正在制版…','Preparing…'),'page'),375)
  try{
    const data=await make()
    clearTimeout(wait)
    downloadFile(data,file)
    notice(t('已生成 ','Ready · ')+file,'send')
    after?.(at)
  }catch(e){
    clearTimeout(wait)
    if(e.message==='writing'&&at.letter)notice(needsSpace(at.letter),'warn')
    else notice(t('未能生成文件，请重试。','Could not prepare the file. Try again.'),'warn')
  }finally{
    app.removeAttribute('aria-busy')
    preparing=false
  }
}
function offerStamp(a,m){
  const name=t('寄景-邮票-','Fieldpost-Stamp-')+n2(a.number)+'.png'
  return offerDownload(name,()=>makeStamp(a,m))
}
function exportCard(l,how){
  const a=catalogue.get(l.painting),copy=structuredClone(l)
  const name=t('寄景-','Fieldpost-')+n2(a.number)+(how==='png'?'.png':how==='sheet'?'-A4.pdf':'.pdf')
  return offerDownload(name,()=>makeCard(copy,how),at=>{
    if(at.kind==='compose'&&!at.wasKept&&!recorded(l)){
      at.wasKept=true
      saveCard(l,true)
      if(route===at)reflectKeep()
    }else storeNow()
  })
}
