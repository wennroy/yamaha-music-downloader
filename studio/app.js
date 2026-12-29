'use strict';
const $=id=>document.getElementById(id), all=sel=>Array.from(document.querySelectorAll(sel));
const paths={
  folder:'M2 6q0-2 2-2h5l3 3h8q2 0 2 2v9q0 2-2 2H4q-2 0-2-2Zm0 4h20',
  back:'M20 12H4l6-6M4 12l6 6',
  keys:'M4 5h16q2 0 2 2v10q0 2-2 2H4q-2 0-2-2V7q0-2 2-2M6 9h.1m3.9 0h.1m3.9 0h.1m3.9 0h.1M6 12h.1m3.9 0h.1m3.9 0h.1m3.9 0h.1M8 15.5h8',
  down:'m6 9 6 6 6-6',download:'M12 3v12m-5-5 5 5 5-5M4 15v4q0 2 2 2h12q2 0 2-2v-4',
  home:'M5 5v14 M19 5 8 12l11 7Z',play:'M6 4.6Q6 3 7.5 3.8l12.1 7.3q1.4.9 0 1.8L7.5 20.2Q6 21 6 19.4Z',pause:'M6 5h3v14H6zm9 0h3v14h-3z',
  loop:'M17 2l4 4-4 4M3 11v-1a4 4 0 0 1 4-4h14M7 22l-4-4 4-4m14-1v1a4 4 0 0 1-4 4H3',
  speaker:'M11 4 6 9H3v6h3l5 5zm4 5a4 4 0 0 1 0 6m3-9a8 8 0 0 1 0 12',
  muted:'M11 4 6 9H3v6h3l5 5zm5 5 6 6m0-6-6 6',
  metro:'M9 3h5l1.7 6M17 14l2 7H4L9 3m2 14 9-13M5 17h13M16 7l3 2',
  plus:'M5 12h14M12 5v14',minus:'M5 12h14',expand:'M9 4H4v5m11-5h5v5M4 15v5h5m6 0h5v-5',shrink:'M4 9h5V4m6 0v5h5M9 20v-5H4m16 0h-5v5',
  cursor:'M3 3 10 21l2.7-7 7.5-3Z M13 14l6 6',
  magnet:'M4 4v9a8 8 0 0 0 16 0V4h-5v9a3 3 0 0 1-6 0V4ZM4 8h5m6 0h5',
  select:'M3 4h4v16H3m18-16h-4v16h4M7 12h10',x:'m6 6 12 12M6 18 18 6',
  info:'M12 21a9 9 0 1 1 0-18 9 9 0 0 1 0 18M12 11v5M12 7.8v.2',
  arrow:'M4 12h16m-6-6 6 6-6 6',music:'M9 17V5l11-2v12M9 17a3 3 0 1 1-6 0 3 3 0 1 1 6 0m11-2a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
  wave:'M3 10v4m4-9v14m5-17v20m5-15v10m4-7v4',midi:'M3 5h18v14H3zm6 0v14m6-14v14M7 5v8h2m4-8v8h2'
};
function icon(name){return '<svg viewBox="0 0 24 24" aria-hidden="true" fill="'+(['play','pause','home'].includes(name)?'currentColor':'none')+'" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round"><path d="'+paths[name]+'"/></svg>'}
all('[data-icon]').forEach(i=>i.innerHTML=icon(i.dataset.icon));
function setIcon(id,name){$(id).querySelector('i').innerHTML=icon(name)}
function pressed(el,b){el.setAttribute('aria-pressed',String(b))}
function notify(message,time=2200){
  clearTimeout(notify.timer);$('toast').textContent=message;$('toast').hidden=false;
  notify.timer=setTimeout(()=>$('toast').hidden=true,time);
}
// Printed sleeve, drawn locally.
{
  const g=$('art').getContext('2d',{willReadFrequently:true});
  const wash=g.createLinearGradient(40,0,250,300);
  wash.addColorStop(0,'#d7ff85');wash.addColorStop(.7,'#aff360');wash.addColorStop(1,'#87cc42');
  g.fillStyle=wash;g.fillRect(0,0,300,300);g.strokeStyle='#162210';g.lineWidth=2.4;
  for(let j=0;j<41;j++){
    const f=j/40;g.beginPath();
    g.moveTo(-12,46+238*f);
    g.bezierCurveTo(120,320-350*f,150,-56+345*f,330,37+200*f);
    g.stroke();
  }
  const pic=g.getImageData(0,0,300,300);
  let seed=1703;
  for(let i=0;i<pic.data.length;i+=4){
    seed=seed*16807%2147483647;
    const t=24*(seed/2147483647-.5);
    for(let j=0;j<3;j++)pic.data[i+j]+=t;
  }
  g.putImageData(pic,0,0);
}
const clamp=(n,a,b)=>Math.max(a,Math.min(b,n)), pad=n=>String(n).padStart(2,'0');
const stamp=s=>pad(Math.floor(Math.max(s,0)/60))+':'+pad(Math.floor(Math.max(s,0))%60);
const precise=s=>{const ms=Math.max(0,Math.round(s*1000));return stamp(ms/1000)+'.'+String(ms%1000).padStart(3,'0')};
let beat=60/135, bar=beat*4, step=beat/2, meter=4;
const takeNames=['V1 原始节奏','V2 节奏微调','V4 修订版','V4_1 无进拍'];
const takes=[...music.notes,revision.notes,trimmed.notes].map((notes,v)=>{
  const edit=[null,null,revision,trimmed][v];
  // V4_1 starts on the bar line. Keep the first note's 14 ms offset.
  const skip=edit===trimmed?2*bar:0,lead=skip?0:notes[0][0];
  const length=edit?edit.length:music.durations[v];
  return {lead,skip,notes:notes.map(([a,b,n,vel,k])=>({a:a-lead,b:b-lead,n,vel,k})),
    length,end:length-lead,peaks:edit?edit.peaks[0]:music.peaks[v],tonePeaks:edit?.peaks};
});
const narrow=()=>innerWidth<=760;
const defaultBars=()=>narrow()?6:16;
const timbres=[
  {label:'原声立式',title:'Upright Bass'},
  {label:'温暖指弹',title:'Fingerstyle Bass',file:'Bass-Warm'},
  {label:'清晰指弹',title:'Electric Bass',file:'Bass-Defined'}
];
// Each row maps the upright, warm and defined sounds to their audio assets.
// Asset 2 is unused. Imported tracks use their own buffer.
const renderIDs=[[0,5,6],[1,3,4],[7,8,9],[10,11,12]];
let tone=2,toneRequest=0;
function peaksForTrack(){
  if(track.imported||!tone)return track.peaks;
  if(track.tonePeaks)return track.tonePeaks[tone];
  return (version?electricPeaks:originalElectricPeaks)[tone-1];
}
function voicesReady(){
  if(track.imported)return;
  for(const t of [0,1,2])if(t!==tone)getAudio(version,t).catch(()=>{});
}
async function selectTone(next){
  const ticket=++toneRequest;
  all('[data-tone]').forEach(el=>el.classList.remove('busy'));
  if(track.imported||tone===next)return;
  const v=version,btn=document.querySelector('[data-tone="'+next+'"]');
  if(playing||pending){
    btn.classList.add('busy');
    try {await getAudio(v,next)}
    catch {if(ticket===toneRequest)notify('无法读取所选音色。请确认网页的 studio 文件夹完整。');return}
    finally{if(ticket===toneRequest)btn.classList.remove('busy')}
    if(ticket!==toneRequest||version!==v||track.imported)return;
  }
  const resume=playing||pending;
  if(resume)pause();
  tone=next;update();draw();
  if(resume)play();else getAudio(version).catch(()=>{});
}
let version=3, track=takes[version],cursor=0, span=defaultBars()*bar, left=-track.lead;
let selection=null,loop=false,snap=true,met=false,drag=null,follow=true;
let volume=.8,prevVolume=.8;
function limits(){
  if(!selection)return [-track.lead,track.end];
  // Keep an early attack at a snapped boundary. Advance BOTH loop edges
  // equally so the loop still spans a precise number of beats in both takes.
  if(track.imported||!snap||selection.some(t=>Math.abs(t/step-Math.round(t/step))>.0001))return selection;
  let pre=0;
  for(const t of selection){
    const original=t+track.skip;
    const candidate=takes[0].notes.find(n=>n.k===Math.round(original/step));
    if(candidate)pre=Math.max(pre,original-candidate.a+.005);
  }
  pre=Math.min(pre,selection[0]+track.lead,.08);
  return [selection[0]-pre,selection[1]-pre];
}
function clampView(t){left=clamp(t,-track.lead,track.end-span)}
function ensureVisible(t){
  if(t<left || t>left+span-.003)clampView(t-.1*span);
}
function zoom(length,anchor=cursor){
  if(anchor<left || anchor>left+span)anchor=left+span/2;
  const k=(anchor-left)/span;
  span=clamp(length,Math.min(track.length,bar),Math.min(track.length,bar*32));
  clampView(anchor-k*span);draw();
}
function useTake(v){
  if(v===version||track.imported)return;
  const resume=playing||pending;
  const atStart=!resume&&!selection&&cursor===0;
  const delta=track.skip-takes[v].skip;
  pause(); version=v;track=takes[v];
  cursor=atStart?0:clamp(cursor+delta,-track.lead,track.end);
  if(selection){
    selection=[Math.max(-track.lead,selection[0]+delta),Math.min(track.end,selection[1]+delta)];
    if(selection[1]-selection[0]<.04){selection=null;loop=false}
  }
  clampView(atStart?-track.lead:left+delta);update();draw();
  if(resume)play();
}
function update(){
  if(!track.imported)all('#spots button').forEach((el,i)=>{
    const bounds=trackPassage(i);
    el.querySelector('span').textContent=bounds.map(t=>stamp(t+track.lead+.0001)).join(" – ");
    el.title='循环试听第 '+(Math.round(bounds[0]/bar)+1)+' 至 '+Math.round(bounds[1]/bar)+' 小节';
    pressed(el,!!selection && loop && selection.every((v,j)=>Math.abs(v-bounds[j])<.001));
  });
  all('[data-v]').forEach(el=>pressed(el,Number(el.dataset.v)===version));
  $('tones').hidden=!!track.imported;
  if(!track.imported){
    $('noteCount').textContent=track.notes.length+' 个音符';
    const chosen=timbres[tone],folder=['v3/original-timing/','v3/','v4/','v4_1/'][version];
    const prefix=tone?folder+chosen.file:['v1/Bass','v2/Bass-135','v4/Bass-135','v4_1/Bass-135'][version];
    $('mid').href=tone?folder+'Bass-Electric.mid':(version?prefix+'.mid':'v1/USERSONG00.MID');
    $('mid').querySelector('small').textContent=tone?'电贝斯':'原声贝斯';
    $('mp3').href=prefix+'.mp3';$('wav').href=prefix+'.wav';
    $('menuTitle').textContent=takeNames[version]+' · '+chosen.label;
    document.querySelector('h1').textContent=chosen.title;
    document.title=chosen.title+' · Bassroom';
    all('[data-tone]').forEach(el=>pressed(el,Number(el.dataset.tone)===tone));
  }
  $('total').textContent=stamp(track.length);
  $('selection').hidden=!selection;$('instructions').hidden=!!selection;
  if(selection)$('range').textContent=selection.map(n=>precise(n+track.lead)).join(' – ')+'  ·  '+(selection[1]-selection[0]).toFixed(2)+' s';
  pressed($('snap'),snap);pressed($('loop'),loop);pressed($('met'),met);
  setIcon('play',playing||pending?'pause':'play');
  $('play').setAttribute('aria-label',playing||pending?'暂停':'播放');
}

// Transport positions are relative to bar one of the selected version.
const assets=[], hooks=[];
let ctx,bus,voice,atTime,atPos,playing=false,pending=false,token=0,clickTimer=0,clicks=[];
window.loadLocal=(v,data)=>{
  try {hooks[v].resolve(Uint8Array.from(atob(data),ch=>ch.charCodeAt(0)).buffer)}
  catch(err){hooks[v].reject(err)}
};
function getAudio(v,t=tone){
  if(v===-1)return Promise.resolve({buffer:track.buffer,delay:0});
  const id=renderIDs[v][t];
  if(!assets[id]){
    assets[id]=new Promise((resolve,reject)=>{
      hooks[id]={resolve,reject};
      const tag=document.createElement('script');
      tag.src='studio/take'+(id+1)+'.js';
      tag.onerror=()=>reject(Error('读取本地音频失败'));
      tag.onload=()=>tag.remove();
      document.head.appendChild(tag);
    }).then(raw=>new OfflineAudioContext(1,1,48000).decodeAudioData(raw))
    .then(buffer=>{
      const samples=buffer.getChannelData(0);
      // Gapless decoders already match the MIDI duration. A soft attack is
      // part of the performance, so only compensate when extra samples exist.
      const onset=takes[v].lead+takes[v].notes[0].a;
      let i=Math.max(0,Math.round((onset-.08)*buffer.sampleRate));
      const stop=i+.17*buffer.sampleRate;
      while(i<stop && Math.abs(samples[i])<.004)i++;
      const difference=i/buffer.sampleRate-onset;
      const delay=buffer.duration-takes[v].length>.008 && difference>.008 && difference<.07?difference:0;
      // The local stems are dual mono. Cache one channel for instant switches.
      const mono=new AudioBuffer({numberOfChannels:1,length:buffer.length,sampleRate:buffer.sampleRate});
      mono.copyToChannel(samples,0);
      return {buffer:mono,delay};
    }).catch(e=>{assets[id]=null;throw e});
  }
  return assets[id];
}
function initSound(){
  if(!ctx){
    ctx=new (window.AudioContext||window.webkitAudioContext)();
    bus=ctx.createGain();bus.gain.value=volume;bus.connect(ctx.destination);
  }
  if(ctx.state==='suspended')return ctx.resume();
  return Promise.resolve();
}
function position(){
  if(!playing)return cursor;
  const [l,r]=limits(),t=atPos+Math.max(0,ctx.currentTime-atTime);
  return loop&&t>=r?l+((t-l)%(r-l)):Math.min(t,r);
}
function stopVoice(){
  clearInterval(clickTimer);
  for(const x of clicks){try{x.stop()}catch{}}
  clicks=[];
  if(voice){
    const {src,gain}=voice;voice=null;
    const now=ctx.currentTime;
    gain.gain.cancelScheduledValues(now);gain.gain.setTargetAtTime(0,now,.002);
    try{src.stop(now+.012)}catch{}
  }
}
function pause(){
  ++token;cursor=position();playing=false;pending=false;
  stopVoice();update();draw();
}
function scheduleClicks(){
  const [l,r]=limits();
  const end=ctx.currentTime+.13;
  const period=r-l;
  while(scheduleClicks.next<end){
    const time=scheduleClicks.next;
    const offset=atPos+time-atTime;
    let t=offset;
    if(loop&&t>=r)t=l+(t-l)%period;
    if(t>=r-.00001 && !loop)break;
    const index=Math.ceil((t-.00001)/beat);
    const untilBeat=Math.max(0,index*beat-t);
    const untilLoop=r-t;
    if(untilLoop<=untilBeat+.00001){
      scheduleClicks.next=time+Math.max(.0001,untilLoop);continue;
    }
    const when=time+untilBeat;
    if(when>end){scheduleClicks.next=when;break}
    if(when>=ctx.currentTime-.01){
      const osc=ctx.createOscillator(),env=ctx.createGain();
      osc.frequency.value=index%meter===0?1450:920;
      env.gain.setValueAtTime(.095,when);env.gain.exponentialRampToValueAtTime(.0001,when+.04);
      osc.connect(env).connect(bus);osc.start(when);osc.stop(when+.05);
      clicks.push(osc);osc.onended=()=>{clicks=clicks.filter(o=>o!==osc)};
    }
    scheduleClicks.next=when+.0005;
  }
}
async function play(){
  const [l,r]=limits();
  if(cursor>=r-.005||cursor<l||(selection&&cursor===selection[0]))cursor=l;
  const job=++token;pending=true;playing=false;stopVoice();update();
  try{
    const [,audio]=await Promise.all([initSound(),getAudio(version)]);
    if(job!==token)return;
    const src=ctx.createBufferSource(),gain=ctx.createGain(),offset=track.lead+audio.delay;
    src.buffer=audio.buffer;
    src.loop=loop;src.loopStart=Math.max(0,l+offset);src.loopEnd=Math.min(src.buffer.duration,r+offset);
    atTime=ctx.currentTime+.018;atPos=cursor;
    gain.gain.setValueAtTime(0,atTime);gain.gain.linearRampToValueAtTime(1,atTime+.003);
    src.connect(gain).connect(bus);
    src.onended=()=>{
      if(job!==token||loop)return;
      playing=false;pending=false;voice=null;stopVoice();cursor=r;update();draw();
    };
    src.start(atTime,Math.max(0,cursor+offset));
    if(!loop){
      const finish=atTime+r-cursor;
      gain.gain.setValueAtTime(1,Math.max(atTime+.003,finish-.007));
      gain.gain.linearRampToValueAtTime(0,finish);
      src.stop(finish);
    }
    voice={src,gain};pending=false;playing=true;follow=true;ensureVisible(cursor);update();
    if(met){scheduleClicks.next=atTime;scheduleClicks();clickTimer=setInterval(scheduleClicks,50)}
    function frame(){
      if(job!==token||!playing)return;
      cursor=position();
      if(follow&&!drag)ensureVisible(cursor);
      draw();requestAnimationFrame(frame);
    }
    frame();voicesReady();
  }catch(e){
    if(job===token){pause();notify('无法播放，请检查 studio 目录中的本地音频文件。',4500);console.error(e)}
  }
}
function toggle(){if(playing||pending)pause();else play()}
function relocate(t,resume=playing||pending){
  pause();
  if(selection&&(t<selection[0]||t>=selection[1])){
    selection=null;loop=false;
  }
  cursor=clamp(t,-track.lead,track.end);follow=true;
  ensureVisible(cursor);update();draw();if(resume)play();
}
function changeMode(name){
  const resume=playing||pending;
  if(resume)pause();
  if(name==='loop')loop=!loop;
  if(name==='met'&&!track.variable)met=!met;
  update();draw();if(resume)play();
}
function unselect(){
  const resume=playing||pending;
  pause();selection=null;loop=false;update();draw();if(resume)play();
}
function setVolume(n){
  volume=clamp(n,0,1);
  if(volume)prevVolume=volume;
  if(ctx)bus.gain.setTargetAtTime(volume,ctx.currentTime,.012);
  $('volume').value=volume*100;
  $('volume').style.setProperty('--fill',volume*100+'%');
  setIcon('mute',volume?'speaker':'muted');
  $('mute').setAttribute('aria-label',volume?'静音':'取消静音');
}

const lime='#c3fb79',lav='#b5a1fb',muted='#92999f',ivory='#fbfff5';
const mono='Menlo, "SF Mono", monospace', sans='"Avenir Next", "PingFang SC", sans-serif';
const black=n=>[1,3,6,8,10].includes(n%12);
const pitch=n=>['C','C♯','D','D♯','E','F','F♯','G','G♯','A','A♯','B'][n%12]+(Math.floor(n/12)-1);
function canvas(id){
  const c=$(id),w=c.clientWidth,h=c.clientHeight,r=Math.min(3,devicePixelRatio||1);
  if(c.width!==Math.round(w*r)||c.height!==Math.round(h*r)){
    c.width=Math.round(w*r);c.height=Math.round(h*r);
  }
  const g=c.getContext('2d',{willReadFrequently:true});g.setTransform(r,0,0,r,0,0);g.clearRect(0,0,w,h);
  return {g,w,h};
}
function rect(g,x,y,w,h,c,r=0){
  g.fillStyle=c;
  if(r){g.beginPath();g.roundRect(x,y,w,h,r);g.fill()}else g.fillRect(x,y,w,h);
}
function label(g,str,x,y,c,sz=11,align='left',font=mono,weight=500){
  g.fillStyle=c;g.font=weight+' '+sz+'px '+font;g.textAlign=align;g.textBaseline='middle';g.fillText(str,x,y);
}
function tri(g,x,y,color){
  g.beginPath();g.moveTo(x-5.5,y);g.lineTo(x+5.5,y);g.lineTo(x,y+7);g.closePath();g.fillStyle=color;g.fill();
}
let overview={},plot={},hits=[];
function wave(){
  const {g,w,h}=canvas('wave'),wh=h-25,mid=wh*.5+2;
  const x=t=>(t+track.lead)/track.length*w;
  const a=x(left),b=x(left+span);
  overview={a,b,x,w,wh,at:i=>i/w*track.length-track.lead};
  rect(g,0,2,w,wh,'#131517',7);
  const clip=(a,b,color)=>{
    g.save();g.beginPath();g.rect(a,2,b-a,wh);g.clip();
    const step=w>760?3:2;
    const peaks=peaksForTrack();
    g.fillStyle=color;
    for(let x=0;x<w;x+=step){
      let p=0;
      const end=Math.min(peaks.length,Math.ceil((x+step)*peaks.length/w));
      for(let j=Math.floor(x*peaks.length/w);j<end;j++)p=Math.max(p,peaks[j]);
      const n=Math.max(.8,(p/255)**.76*(wh*.46));
      g.fillRect(x,mid-n,step-.9,n*2);
    }
    g.restore();
  };
  clip(0,w,'#697074');
  rect(g,a,2,b-a,wh,'#bcfa7a14',5);
  clip(a,b,'#b5e674');
  g.strokeStyle='#bcf579cc';g.lineWidth=1;g.beginPath();g.roundRect(a+.5,2.5,b-a-1,wh-1,5);g.stroke();
  for(const p of [a,b]){
    let edge=clamp(p-3,0,w-6);rect(g,edge,mid-11,6,22,lime,2.5);
    rect(g,edge+2.5,mid-5,1,10,'#465e2e');
  }
  if(selection){
    const start=x(selection[0]),finish=x(selection[1]);
    rect(g,start,2,Math.max(2,finish-start),wh,'#bbabff55');rect(g,start,2,1,wh,lav);rect(g,finish,2,1,wh,lav);
  }
  const px=x(cursor);
  rect(g,px-.75,0,1.5,wh+4,ivory);
  const tick=w<660?60:30;
  for(let s=0;s<track.length;s+=tick){
    const p=s*w/track.length;
    if(w-p<54)break;
    label(g,stamp(s),p,h-7,muted,10.5,s?'center':'left');
  }
  label(g,stamp(track.length),w,h-7,muted,10.5,'right');
}
function roll(){
  const {g,w,h}=canvas('roll'),side=w<650?43:64,ruler=29,velocity=Math.round(h*.21),
    bottom=h-velocity,wide=w-side,px=wide/span;
  const notes=track.notes.filter(o=>o.b>=left&&o.a<=left+span);
  const lo=track.imported?track.lo:Math.min(28,...notes.map(o=>o.n-1));
  const hi=track.imported?track.hi:Math.max(40,...notes.map(o=>o.n+1));
  const row=(bottom-ruler)/(hi-lo+1);
  const x=t=>side+(t-left)*px, y=n=>ruler+(hi-n)*row;
  plot={x,w,h,ruler,side,bottom,px,at:i=>left+(i-side)/px};
  hits=[];
  rect(g,0,0,w,ruler,'#191b1d');
  rect(g,0,bottom,w,velocity,'#16181a');
  for(let n=lo;n<=hi;n++){
    const top=y(n);
    rect(g,side,top,wide,row,black(n)?'#151719':'#1b1d1f');
    rect(g,side,top,wide,1,n%12===11?'#373b3d':'#ffffff06');
  }
  const first=Math.floor(left/beat),last=Math.ceil((left+span)/beat);
  const barWidth=bar*px, stride=barWidth<32?4:barWidth<52?2:1;
  g.save();g.beginPath();g.rect(side,0,wide,h);g.clip();
  if(track.variable){
    let unit=span>25?5:span>7?2:1;
    while(unit*px<55)unit*=2;
    for(let t=Math.ceil(left/unit)*unit;t<left+span;t+=unit){
      rect(g,x(t),0,1,h,'#ffffff20');label(g,stamp(t),x(t)+4,14,muted,10);
    }
  }else for(let k=first;k<=last;k++){
    const pos=x(k*beat),strong=k%meter===0;
    if(strong||px*beat>9)rect(g,Math.round(pos),strong?0:ruler,1,h,strong?'#ffffff22':'#ffffff0c');
    if(px*step>=22)rect(g,Math.round(pos+px*step),ruler,1,h,'#ffffff08');
    if(strong&&k>=0&&k/meter%stride===0&&pos<w-15)
      label(g,String(1+k/meter),pos+6,14,'#bbc0c3',11);
    if(!strong&&barWidth>265)label(g,(k%meter+meter)%meter+1,pos+6,14,'#696e74',10);
  }
  if(left<-.1&&x(0)>side+34)label(g,'预备',Math.max(side+6,x(-bar)+6),14,'#8d9397',10,'left',sans);
  if(selection){
    const s=x(selection[0]),e=x(selection[1]);
    rect(g,side,0,s-side,h,'#0002');rect(g,e,0,w-e,h,'#0002');
    rect(g,s,0,e-s,h,'#c3fb7910');rect(g,s,0,e-s,ruler,'#c3fb7920');
  }
  const active=new Set();
  const accent=version?lime:'#bdaaff';
  for(const note of notes){
    const nx=x(note.a),ny=y(note.n)+1.6,nw=Math.max(2.5,(note.b-note.a)*px-.6),nh=Math.max(1,row-Math.min(row*.25,3.2));
    const live=playing&&cursor>=note.a&&cursor<note.b;
    if(live)active.add(note.n);
    const inside=!selection||(note.a<selection[1]&&note.b>selection[0]);
    g.globalAlpha=(inside?1:.53)*(.64+note.vel/290);
    rect(g,nx,ny,nw,nh,live?ivory:accent,Math.min(3,nw/3));
    g.globalAlpha=1;
    if(nw>33&&nh>10)label(g,pitch(note.n),nx+6,ny+nh*.5+.4,'#202a19',10,'left',sans,650);
    const height=(velocity-13)*note.vel/127;
    const vw=clamp(px*.085,2,7);
    rect(g,nx,h-height,vw,height,live?ivory:version?'#b19af2':'#9bd9fd',Math.min(2,vw/2));
    hits.push({nx,ny,nw,nh,note});
  }
  rect(g,side,ruler-1,wide,1,'#373a3e');rect(g,side,bottom,wide,1,'#393c41');
  if(selection)for(const [i,t] of selection.entries()){
    const p=x(t);
    rect(g,p-1,0,2,h,lime);
    rect(g,p+(i?-9:0),0,9,18,lime,2);rect(g,p+(i?-5:4),4,1,10,'#425b27');
  }
  const pos=x(cursor);
  if(pos>=side&&pos<=w){
    rect(g,pos-.7,0,1.4,h,ivory);tri(g,pos,0,ivory);
  }
  g.restore();
  rect(g,0,0,side,ruler,'#202225');label(g,track.variable?'时间':'小节',side/2,15,'#a9aeb3',11,'center',sans);
  // Keep physical key shapes, with one lane per MIDI semitone.
  rect(g,0,ruler,side,bottom-ruler,'#d4d6d6');
  for(let n=lo;n<=hi;n++){
    const top=y(n);
    if(!black(n)){
      const u=black(n+1)?.5:0,d=black(n-1)?.5:0;
      const a=Math.max(ruler,top-row*u),b=Math.min(bottom,top+row*(1+d));
      rect(g,0,a,side,b-a,active.has(n)?accent:'#c9ccce');
      rect(g,0,b-.8,side,.8,'#777b7f');
      if(n%12===0||row>=10&&[29,33,38,41,45].includes(n))
        label(g,pitch(n),side-5,top+row*.5,'#494d50',w<650?9:10,'right',mono,600);
    }
  }
  for(let n=lo;n<=hi;n++){
    if(black(n)){
      const k=side*.53;
      rect(g,-3,y(n)+.6,k+3,Math.max(1,row-1),active.has(n)?accent:'#292c2f',2);
      rect(g,0,y(n)+row-3,k-2,1,'#111214');
    }
  }
  rect(g,0,bottom,side,velocity,'#202225');label(g,'力度',side/2,bottom+16,'#a1a6ab',11,'center',sans);
  label(g,'127',side/2,bottom+33,'#7b8085',9,'center');
  label(g,'0',side/2,h-9,'#7b8085',9,'center');
}
function draw(){
  wave();roll();
  const time=precise(track.lead+cursor);
  $('current').innerHTML=time.slice(0,-4)+'<small>'+time.slice(-4)+'</small>';
  const tick=Math.max(0,cursor/beat)+.000001;
  $('loc').textContent=track.variable?'按原文件变速':cursor<-.0001?'预备小节':'第 '+(1+Math.floor(tick/meter))+' 小节  ·  第 '+(1+Math.floor(tick%meter))+' 拍';
  $('in').disabled=span<=bar+.001;$('out').disabled=span>=Math.min(track.length,bar*32)-.001;
  $('zoomReset').textContent=track.variable?(Math.round(span*10)/10)+' s':(Math.round(span/bar*10)/10)+' 小节';
  document.querySelector('.legend b').style.background=version?lime:'#bdaaff';
  document.querySelector('.legend.vel b').style.background=version?lav:'#9bd9fd';
}

function point(el,e){
  const box=el.getBoundingClientRect();
  return [clamp(e.clientX-box.left,0,box.width),clamp(e.clientY-box.top,0,box.height)];
}
function quant(t){return clamp(snap?Math.round(t/step)*step:t,-track.lead,track.end)}
function bounds(a,b){
  let u=quant(Math.min(a,b)),v=quant(Math.max(a,b));
  if(v-u<.04){v=Math.min(track.end,u+(snap?step:.08));u=Math.min(u,v-.04)}
  return [u,v];
}
const rollEl=$('roll'),waveEl=$('wave'),tip=$('tip');
function edgeAt(x){
  if(!selection)return null;
  if(Math.abs(plot.x(selection[0])-x)<7)return 0;
  if(Math.abs(plot.x(selection[1])-x)<7)return 1;
  return null;
}
function waveMode(x){
  const {a,b}=overview;
  const limit=Math.min(8,(b-a)*.3);
  if(Math.abs(x-a)<limit)return 'left';
  if(Math.abs(x-b)<limit)return 'right';
  return x>=a&&x<=b?'pan':'jump';
}
function pointerStart(e){
  if(e.button!==0||drag)return;
  const el=e.currentTarget,[x,y]=point(el,e);
  if(el===rollEl&&x<plot.side)return;
  el.setPointerCapture(e.pointerId);
  tip.hidden=true;
  const resume=playing||pending;
  const edge=edgeAt(x),isRoll=el===rollEl;
  const mode=isRoll?(edge!==null?'edge':y<plot.ruler?'seek':'select'):waveMode(x);
  const start=isRoll?plot.at(x):overview.at(x);
  drag={el,id:e.pointerId,mode,x,edge,start,left,span,old:selection,resume,moved:false,orig:position(),oldLoop:loop};
  initSound().catch(()=>{});
  getAudio(version).catch(()=>{});
  if(!['pan','left','right'].includes(mode))pause();
}
function pointerMove(e){
  const el=e.currentTarget,[x,y]=point(el,e);
  if(!drag){
    if(el===waveEl){
      const mode=waveMode(x);
      waveEl.style.cursor=mode==='pan'?'grab':mode==='jump'?'pointer':'ew-resize';
    }else{
      rollEl.style.cursor=edgeAt(x)!==null?'ew-resize':x<plot.side?'default':y<plot.ruler?'pointer':'crosshair';
      const hit=hits.find(o=>x>=o.nx-1&&x<=o.nx+o.nw+1&&y>=o.ny&&y<=o.ny+o.nh);
      if(!hit||x<plot.side){tip.hidden=true;return}
      const n=hit.note,d=Math.round((n.a-n.k*step)*1000);
      tip.innerHTML='<b>'+pitch(n.n)+'</b>　力度 '+n.vel+'　'+Math.round((n.b-n.a)*1000)+' ms<br>'+precise(n.a+track.lead)+'　'+(track.imported?'':(d>0?'晚 '+d:d<0?'早 '+(-d):'偏差 0')+' ms');
      tip.hidden=false;
      tip.style.left=clamp(x+12,2,plot.w-tip.offsetWidth-6)+'px';
      tip.style.top=(y>78?y-tip.offsetHeight-10:y+21)+'px';
    }
    return;
  }
  if(drag.id!==e.pointerId||drag.el!==el)return;
  if(!drag.moved&&Math.abs(drag.x-x)<3)return;
  drag.moved=true;
  const delta=(x-drag.x)*track.length/overview.w;
  const p=clamp(plot.at(Math.max(plot.side,x)),-track.lead,track.end);
  switch(drag.mode){
    case 'select':case 'edge':
      selection=bounds(drag.mode==='edge'?drag.old[1-drag.edge]:drag.start,p);
      cursor=selection[0];break;
    case 'seek':cursor=p;break;
    case 'pan':follow=false;clampView(drag.left+delta);el.style.cursor='grabbing';break;
    case 'left':
      follow=false;span=clamp(drag.span-delta,Math.min(bar,track.length),Math.min(32*bar,drag.left+drag.span+track.lead));clampView(drag.left+drag.span-span);break;
    case 'right':
      follow=false;span=clamp(drag.span+delta,Math.min(bar,track.length),Math.min(32*bar,track.end-drag.left));break;
    case 'jump':cursor=overview.at(x);clampView(cursor-span*.4);break;
  }
  update();draw();
}
function pointerEnd(e){
  if(!drag||drag.id!==e.pointerId)return;
  const d=drag;drag=null;
  const [x]=point(d.el,e);
  if(d.el.hasPointerCapture(e.pointerId))d.el.releasePointerCapture(e.pointerId);
  if(e.type==='pointercancel'){
    selection=d.old;span=d.span;left=d.left;loop=d.oldLoop;
    if(!playing&&!pending){cursor=d.orig;if(d.resume)play()}
    update();draw();return;
  }
  if(['left','right','pan'].includes(d.mode)&&d.moved)return;
  if(d.moved&&(d.mode==='select'||d.mode==='edge')){
    loop=true;update();draw();play();return;
  }
  if(d.mode==='edge'&&!d.moved){if(d.resume)play();return}
  const t=d.el===rollEl?plot.at(Math.max(x,plot.side)):overview.at(x);
  if(d.el===waveEl&&(t<left||t>left+span))clampView(t-.35*span);
  relocate(t,d.resume||d.moved);
}
for(const el of [rollEl,waveEl]){
  el.addEventListener('pointerdown',pointerStart);el.addEventListener('pointermove',pointerMove);
  el.addEventListener('pointerleave',()=>{tip.hidden=true});
  el.addEventListener('pointerup',pointerEnd);el.addEventListener('pointercancel',pointerEnd);
  el.addEventListener('wheel',e=>{
    if(drag)return;
    if(e.ctrlKey||e.metaKey){
      e.preventDefault();zoom(span*Math.exp(e.deltaY*.012),(el===rollEl?plot:overview).at(point(el,e)[0]));
    }else if(Math.abs(e.deltaX)>Math.abs(e.deltaY)||e.shiftKey){
      e.preventDefault();follow=false;clampView(left+(e.deltaX||e.deltaY)/plot.px);draw();
    }
  },{passive:false});
}
// Locate separated two-bar windows with the largest mean correction.
const candidates=[];
for(let i=0;i<127;i++){
  const a=i*bar,b=a+bar*2;
  const notes=takes[0].notes.filter(n=>n.k>=8*i&&n.k<8*i+16);
  if(notes.length>=8)candidates.push({a,b,score:notes.reduce((s,n)=>s+Math.abs(n.a-n.k*step),0)/notes.length});
}
const passages=[];
for(const {a,b} of candidates.sort((a,b)=>b.score-a.score)){
  if(passages.every(r=>Math.abs(r[0]-a)>bar*8))passages.push([a,b]);
  if(passages.length===3)break;
}
passages.sort((a,b)=>a[0]-b[0]);
function trackPassage(i){return passages[i].map(t=>t-track.skip)}
passages.forEach((_,i)=>{
  const btn=document.createElement('button');
  btn.innerHTML='<i>'+icon('play')+'</i><span></span>';
  btn.onclick=()=>{
    const [a,b]=trackPassage(i);
    pause();selection=[a,b];cursor=a;loop=true;span=bar*(narrow()?4:6);clampView(a-(span-b+a)*.5);
    update();draw();play();
  };
  $('spots').appendChild(btn);
});
function focusMode(){
  const on=document.body.classList.toggle('focus');
  pressed($('expand'),on);setIcon('expand',on?'shrink':'expand');draw();
}
function showHelp(method=false){
  $('dialogTitle').textContent=method?'节奏微调方法':'快捷键';
  const keys=[['播放或暂停','Space'],['原始节奏 / 微调 / 修订 / 无进拍','1 / 2 / 4 / 5'],['原声立式 / 温暖指弹 / 清晰指弹','Z / X / C'],['前后移动一拍','← / →'],['前后移动一小节','⇧ ← / ⇧ →'],['放大 / 缩小','+ / −'],['循环播放','L'],['节拍器','M'],['吸附到八分音符','S'],['专注模式','F'],['取消选区','Esc']];
  $('dialogContent').innerHTML=method?
    '<p>从第一声贝斯开始计算，把 800 次起音与 135 BPM 下对应的八分音符拍点比较，取偏差绝对值的平均数。连续音符按前后顺序匹配，同时弹下的音保持同步。</p><p>V2 将起音向拍点移动约 65%，最大移动 72 毫秒。保留音高、力度和大部分音长。三段示例按两小节内的平均偏差选取。</p><p>原录音的 MIDI 速度标记为 120。V2 已按 135 BPM 重新换算，两个版本均有一个预备小节。切换时以第一声贝斯对齐。</p><p>V4 在微调版的基础上删去了第 8 小节多弹的一个 C2，其余音符和时间均保持不变。V4_1 从 V4 第 3 小节开始，没有预备小节。</p>':
    keys.map(([a,b])=>'<div class="shortcut"><span>'+a+'</span><kbd>'+b+'</kbd></div>').join('')+'<p>拖动波形亮框浏览全曲，拖动两侧缩放。在下方音符区拖选即可循环试听，拖动选区边缘调整范围。单击空白位置定位。</p><p>音色和节奏可以独立切换。WAV 和 MP3 保留当前声音。两款指弹 MIDI 使用同一电贝斯音色编号，实际声音由接收设备决定。</p>';
  $('dialog').showModal();
}
function menu(open){$('menu').hidden=!open;$('downloads').setAttribute('aria-expanded',String(open))}
$('downloads').onclick=()=>menu($('menu').hidden);
document.addEventListener('click',e=>{if(!e.target.closest('#downloads'))menu(false)});
$('help').onclick=()=>showHelp();$('explain').onclick=()=>showHelp(true);
$('closeDialog').onclick=()=>$('dialog').close();
$('dialog').onclick=e=>{if(e.target===$('dialog'))$('dialog').close()};
$('play').onclick=toggle;$('home').onclick=()=>relocate(-track.lead);
$('met').onclick=()=>changeMode('met');$('loop').onclick=()=>changeMode('loop');
$('volume').oninput=e=>setVolume(e.target.value/100);
$('mute').onclick=()=>setVolume(volume?0:prevVolume);
$('snap').onclick=()=>{if(track.variable)return;snap=!snap;update();notify(snap?'已吸附到八分音符':'自由选段')};
$('expand').onclick=focusMode;$('clear').onclick=unselect;
$('in').onclick=()=>zoom(span/2);$('out').onclick=()=>zoom(span*2);
$('zoomReset').onclick=()=>zoom(bar*defaultBars());
all('[data-tone]').forEach(btn=>btn.onclick=()=>selectTone(+btn.dataset.tone));
all('[data-v]').forEach(btn=>btn.onclick=()=>useTake(+btn.dataset.v));
document.addEventListener('keydown',e=>{
  if(e.ctrlKey||e.metaKey||e.altKey||$('dialog').open||drag)return;
  if(e.target.tagName==='INPUT'&&e.key.startsWith('Arrow'))return;
  const key=e.key.toLowerCase();
  if(key==='escape'){
    if(!$('menu').hidden)menu(false);else if(selection)unselect();else if(document.body.classList.contains('focus'))focusMode();
    return;
  }
  const stepBy=direction=>{
    const [a,b]=limits();relocate(clamp(position()+direction*(e.shiftKey?bar:beat),a,b-.01));
  };
  const shortcuts={' ':toggle,arrowleft:()=>stepBy(-1),arrowright:()=>stepBy(1),home:()=>$('home').click(),
    '1':()=>useTake(0),'2':()=>useTake(1),'4':()=>useTake(2),'5':()=>useTake(3),z:()=>selectTone(0),x:()=>selectTone(1),c:()=>selectTone(2),'+':()=>$('in').click(),'=':()=>$('in').click(),'-':()=>$('out').click(),
    f:focusMode,l:()=>changeMode('loop'),m:()=>changeMode('met'),s:()=>$('snap').click(),'?':()=>showHelp()};
  if(shortcuts[key]){e.preventDefault();if(!e.repeat||key.startsWith('arrow'))shortcuts[key]()}
});
new ResizeObserver(draw).observe($('roll'));
update();draw();
getAudio(version).catch(()=>{});
