// Ink drawings on a 24 point square. Labels and targets belong to each button.
const signs={
  left:'M20 12H4 M11 5 4 12l7 7',right:'M4 12H20 M13 5l7 7-7 7',
  previous:'M15.5 4.5 8 12l7.5 7.5',next:'M8.5 4.5 16 12 8.5 19.5',
  up:'M12 20V4m-7 7 7-7 7 7',down:'M12 4v16m-7-7 7 7 7-7',
  back:'M14.8 4 6.8 12l8 8',x:'M5.3 5.3 18.7 18.7 M5.3 18.7 18.7 5.3',
  plus:'M12 5v14M5 12h14',minus:'M5 12h14',check:'m3.8 12.6 5.3 5.3L20 6.5',
  zoom:'M20.8 20.8l-5.4-5.4 M10 2.8a7.3 7.3 0 1 0 0 14.6A7.3 7.3 0 0 0 10 2.8Z',
  expand:'M3.75 10V4h6M4 4l6.5 6.5M20.25 14v6h-6M20 20l-6.5-6.5',
  shrink:'M10.5 4.5v6h-6M10.2 10.2 4 4M13.5 19.5v-6h6M13.8 13.8 20 20',
  mark:'M7.8 3h8.4c1.3 0 2.3 1 2.3 2.3v15.2c0 .5-.3.6-.7.3l-5.8-4.2-5.8 4.2c-.4.3-.7.2-.7-.3V5.3C5.5 4 6.5 3 7.8 3Z',
  compare:'M5 4.7h14a2.8 2.8 0 0 1 2.8 2.8v9a2.8 2.8 0 0 1-2.8 2.8H5A2.8 2.8 0 0 1 2.2 16.5v-9A2.8 2.8 0 0 1 5 4.7ZM12 5v14',
  over:'M16 12v6.5a2.5 2.5 0 0 1-2.5 2.5h-8A2.5 2.5 0 0 1 3 18.5v-8A2.5 2.5 0 0 1 5.5 8H12m-4 0V5.5A2.5 2.5 0 0 1 10.5 3h8A2.5 2.5 0 0 1 21 5.5v8a2.5 2.5 0 0 1-2.5 2.5H16',
  pen:'M13 4H6.5a3 3 0 0 0-3 3v10.5a3 3 0 0 0 3 3H17a3 3 0 0 0 3-3V11M9 15l1-3.8L18.8 2.4c.6-.6 1.2-.6 1.8 0l1 1c.6.6.6 1.2 0 1.8L12.8 14 9 15Z M17.6 3.8l2.6 2.6',
  wander:'M12 2.4a9.6 9.6 0 1 0 .01 0ZM7.6 16.4l2.8-6 6-2.8-2.8 6-6 2.8Zm2.8-6 3.2 3.2',
  gallery:'M5 4h14q2.5 0 2.5 2.5v11Q21.5 20 19 20H5q-2.5 0-2.5-2.5v-11Q2.5 4 5 4ZM3 16.3l5.7-5.5q1.2-1.1 2.4 0L19.8 20m-5.5-6 2.3-2.2q1-.9 2.1 0l2.8 2.6M15.9 8a1.08 1.08 0 1 0 .1 0Z',
  mail:'M5 4.9h14q2.6 0 2.6 2.6v9q0 2.6-2.6 2.6H5q-2.6 0-2.6-2.6v-9q0-2.6 2.6-2.6ZM3.4 6l7.2 6.2q1.4 1.2 2.8 0L20.6 6',
  cut:'M3 8V5.5Q3 3 5.5 3H8m8 0h2.5Q21 3 21 5.5V8m0 8v2.5q0 2.5-2.5 2.5H16m-8 0H5.5Q3 21 3 18.5V16m4.1-8.9h9.8v9.8H7.1Z',
  flip:'M20 12.5A8 8 0 0 0 6 6.8L4 9m0-5v5h5M4 11.5a8 8 0 0 0 14 5.7l2-2.2m0 5v-5h-5',
  reset:'M4 9a8.4 8.4 0 1 1 .4 7M4 3.2V9h5.8',
  fit:'M2.4 4H21.6V20H2.4ZM6 8l3.5 3.5M6 11.4V8h3.4M18 16l-3.5-3.5M18 12.6V16h-3.4',
  info:'M12 2.5a9.5 9.5 0 1 0 .01 0zM11 10.8h1.4V17m-2.2 0h4.3M12 6.8a.56.56 0 1 0 .01 0Z',
  help:'M12 2.5a9.5 9.5 0 1 0 .01 0zM9.1 9.3c0-3.3 5.8-3.5 5.8 0 0 2.6-2.9 2.1-2.9 4.5M12 17a.46.46 0 1 0 .01 0Z',
  link:'M10.8 6.7 13 4.5a4.7 4.7 0 1 1 6.5 6.6l-3.1 3c-1.8 1.8-4.6 1.8-6.5 0m3.3 3.2L11 19.5a4.7 4.7 0 0 1-6.5-6.6l3.1-3c1.8-1.8 4.6-1.8 6.5 0',
  unlink:'M13 4.5a4.7 4.7 0 0 1 6.5 6.6L16.4 14m-3.2 3.3L11 19.5a4.7 4.7 0 0 1-6.5-6.6l3.1-3M3 3l18 18',
  external:'M5 19 19 5M7 5H19V17',
  send:'M8 8H6q-2 0-2 2v9q0 2 2 2h12q2 0 2-2v-9q0-2-2-2h-2M12 15V2m-4 4 4-4 4 4',
  import:'M8 3H6q-2 0-2 2v14q0 2 2 2h12q2 0 2-2V5q0-2-2-2h-2M12 3v12m-4-4 4 4 4-4',
  warn:'M10.5 3.7Q12 1 13.5 3.7l8.2 14.5q1.4 2.4-1.2 2.4h-17q-2.6 0-1.2-2.4ZM12 9v4.5m0 3.5v-.6',
  switch:'M2 12h20M7 7l-5 5 5 5m10-10 5 5-5 5',
  portrait:'M7.4 2.5h9.2q2.4 0 2.4 2.4v14.2q0 2.4-2.4 2.4H7.4Q5 21.5 5 19.1V4.9q0-2.4 2.4-2.4Z',
  sheet:'M4.5 4.3h15q2.4 0 2.4 2.4v10.6q0 2.4-2.4 2.4h-15q-2.4 0-2.4-2.4V6.7q0-2.4 2.4-2.4Z',
  page:'M7 2h6l6 6v11.5A2.5 2.5 0 0 1 16.5 22h-10A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2ZM13 2v4q0 2 2 2h4M8 12.5h7.5M8 16.5h6.5',
  repeat:'M16 8V5q0-2-2-2H5Q3 3 3 5v9q0 2 2 2h3m2-8h9q2 0 2 2v9q0 2-2 2h-9q-2 0-2-2v-9q0-2 2-2Zm1.5 6.5h6m-3-3v6',
  trash:'M3.5 5.8h17M8.5 5.5V4q0-2 2-2h3q2 0 2 2v1.5m-10 .3.8 13Q6.4 21 8.5 21h7q2.1 0 2.2-2.2l.8-13m-8.7 4 .3 7m4.1-7-.3 7',
  scissors:'M8 15.8 21 3M8 8.2 21 21M6 3a3 3 0 1 0 .01 0zM6 15a3 3 0 1 0 .01 0z',
  quote:'M8 6C5 8 3 11 3 14.6c0 4.8 6.6 4.8 6.6.6 0-2-1.5-3.2-3.5-3.2 0-1.2 1.4-3.5 3.2-4.8ZM19 6c-3 2-5 5-5 8.6 0 4.8 6.6 4.8 6.6.6 0-2-1.5-3.2-3.5-3.2 0-1.2 1.4-3.5 3.2-4.8Z'
}
const birdPath='M0 5.8 25.4 14.8 36.5 10.6 22.4 21.5ZM10 16 19.6 22.5 .6 31.7 12.4 20.9ZM9 39 25 21.1 41.5 5.9 47.4 6.9 54 10 46.6 10.1 40.5 17.3 35.4 19.6ZM28.8 11.1 35 1 38.7 5.2ZM23.6 30.4 33.5 23.1 28.6 30.4Z'
const bird=()=>`<svg class="bird" aria-hidden="true" viewBox="0 0 54 40"><path fill="currentColor" d="${birdPath}"/></svg>`
function ih(name){
  if(!name)return ''
  let drawing
  if(name==='more')drawing=[4.6,12,19.4].map(x=>`<circle cx="${x}" cy="12" r="1.65" stroke="none" fill="currentColor"/>`).join('')
  else if(name==='tiles'||name==='squares'){
    const l=name==='squares'?3:2
    drawing=Array.from({length:l*l},(_,i)=>`<rect x="${3+(i%l)*20/l}" y="${3+Math.floor(i/l)*20/l}" width="${20/l-2.6}" height="${20/l-2.6}" rx="1"/>`).join('')
  }else if(name==='saved')drawing=`<path d="${signs.mark}" fill="currentColor"/>`
  else drawing=`<path d="${signs[name]||signs.info}"/>`
  return `<svg class="symbol icon-${name}" viewBox="0 0 24 24" aria-hidden="true" focusable="false">${drawing}</svg>`
}
function button(action,label,icon='',cls='quiet',opt=''){
  const solo=cls.split(' ').includes('tool')
  return `<button type="button" data-do="${h(action)}" class="${cls}" ${solo?definition(label,label):''} ${opt}>${ih(icon)}${solo?'':'<span>'+h(label)+'</span>'}</button>`
}
const iconBtn=(action,label,sign,more='',opt='')=>button(action,label,sign,'tool '+more,opt)
const selected=(v,extra='')=>'aria-pressed="'+(v?'true':'false')+'" '+extra
function bookmark(a,extra=''){
  const label=(saved(a)?t('取消收藏','Remove bookmark'):t('收藏','Bookmark'))+' '+pick(a.name)
  return iconBtn('save:'+a.number,label,saved(a)?'saved':'mark','keep '+extra,selected(saved(a)))
}
const writeButton=(a,s='')=>button('compose:'+a.number,t('写张画笺','Write a card'),'pen','primary '+s)
const compareButton=a=>button('compare:'+a.number,t('两幅对看','Compare'),'compare','text-button')
