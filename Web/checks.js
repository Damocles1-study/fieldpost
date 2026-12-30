// Development entry points, deliberately excluded from the public file.
window.pressProof={
 works,scenes,dateLine,letterText,loadType,handwriting,impression,newCard,nth,makeStamp,makeCard,
 offerDownload,offerStamp,exportCard,saveCard,loaded,cutSquare,placement,cardSizes,
 areaNow,compareModes,legend:fontLists,comparable,takePocket,combine,storeNow,pocketBytes,pocketKey,
 get problem(){return problem},get scene(){return route},get data(){return pocket},get shelf(){return wall},
 route(k,n,opts){
    pocket.locale=Number(opts.includes('en'))
    pocket.largerLabels=opts.includes('large')
    pocket.skin=opts.includes('dark')?'dark':'light'
    if(k==='home'||k==='index')pocket.page=mod(n-1,24)
    if(k==='study'||k==='compare')pocket.page=mod(n-1,24)
    if(k==='gallery'){
      wall.dense=opts.includes('dense')
      wall.group=''
      wall.find=opts.includes('find')
      wall.query=opts.includes('monet')?'moNÉT':''
      wall.saved=opts.includes('saved')
    }
    if(k==='compare'){
      openPair(left(currentScene()))
      if(opts.includes('overlay'))viewAction('duo','overlay')
      if(opts.includes('unlink'))viewAction('link')
      if(opts.includes('more'))zoomButton(1)
    }
    else if(k==='quiet'){openWork(n);viewAction('quiet')}
    else if(k==='cut')openCut(nth(n))
    else if(k==='study')openWork(n)
    else if(k==='compose'){
      const l=newCard(nth(n))
      if(opts.includes('portrait'))l.format='portrait'
      if(opts.includes('postcard'))l.format='postcard'
      if(opts.includes('fitted'))l.fitted=true
      for(const v of opts)if(Object.hasOwn(stock,v))l.stock=v
      for(const v of opts)if(Object.hasOwn(faces,v))l.script=v
      if(opts.includes('sign')){l.from=t('林','Alice');l.to=t('阿禾','Dear Louise,')}
      if(opts.includes('long'))l.message='一张画笺'.repeat(150)
      if(opts.includes('signed'))saveCard(l,true)
      editCard(l)
      route.backSide=opts.includes('back')
      if(route.backSide)revise()
    }else if(k==='mail'){
      pocket.letters=[]
      pocket.page=opts.includes('pond')?1:0
      for(let j=0;j<n;j++){
        const l=newCard(nth([1,18,13,5,15,2,27,12,22][j%9]))
        l.lang=j%2
        l.message=seed(catalogue.get(l.painting),l.lang)
        l.stock=Object.keys(stock)[j%5]
        l.format=['letter','postcard','portrait','letter'][j%4]
        if(j%3===2)l.script=l.lang?'brush':'columns'
        pocket.letters.push(l)
      }
      route={kind:'mail'}
      draw(true)
    }
    else{route={kind:k};draw(true)}
 }
}
