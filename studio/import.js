'use strict';
// Local-only SMF preview. Decode tempo changes before creating the audio buffer.
// MIDI control/SysEx data never goes to any device.
function readNotes(bytes){
  const {header,tracks}=readSMF(bytes);
  if(!header.ticksPerBeat||header.format>1||header.numTracks!==tracks.length)throw Error('需要标准 MIDI 0 或 1 格式，且使用节拍时间。');
  const events=[];
  tracks.forEach((list,index)=>{
    let t=0;
    for(const e of list){
      if(!Number.isInteger(e.deltaTime)||e.deltaTime<0)throw Error('MIDI 时间数据无效。');
      t+=e.deltaTime;events.push({t,index,e});
    }
  });
  events.sort((a,b)=>a.t-b.t);
  let tempo=500000,last=0,seconds=0,num=4,den=4,variable=false;
  const open=new Map(),notes=[];
  for(const {t,index,e} of events){
    seconds+=(t-last)*tempo/(1e6*header.ticksPerBeat);
    if(!Number.isFinite(seconds)||seconds>600)throw Error('本地试听支持最长 10 分钟的 MIDI。');
    last=t;
    if(e.type==='setTempo'){
      if(!e.microsecondsPerBeat)throw Error('速度信息无效。');
      if(t>0&&tempo!==e.microsecondsPerBeat)variable=true;
      tempo=e.microsecondsPerBeat;
    }else if(e.type==='timeSignature'){
      if(t>0&&(e.numerator!==num||e.denominator!==den))variable=true;
      num=e.numerator;den=e.denominator;
    }else if(e.type==='noteOn'||e.type==='noteOff'){
      if(!(e.noteNumber>=0&&e.noteNumber<=127&&e.velocity>=0&&e.velocity<=127))throw Error('音符格式无效。');
      const key=[index,e.channel,e.noteNumber].join('/');
      if(e.type==='noteOn'&&e.velocity>0){
        if(notes.length>=12000)throw Error('本地试听支持最多 12,000 个音符。');
        const note={a:seconds,b:null,n:e.noteNumber,vel:e.velocity};
        notes.push(note);
        if(!open.has(key))open.set(key,[]);
        open.get(key).push(note);
      }else{
        const note=open.get(key)?.shift();if(note)note.b=seconds;
      }
    }
  }
  if(!notes.length)throw Error('没有找到可播放的音符。');
  for(const n of notes)n.b=Math.max(n.a+.01,n.b??seconds);
  variable=variable||num<1||num>16||den!==4||tempo<150000||tempo>3000000;
  const program=events.find(({e})=>e.type==='programChange'&&e.channel===1)?.e.programNumber;
  return {notes,tempo,num,den,variable,seconds,program};
}
function recognize(notes){
  return takes.findIndex(t=>notes.length===t.notes.length&&notes.every((n,i)=>{
    const o=t.notes[i];return n.vel===o.vel&&n.n===o.n&&Math.abs(n.a-o.a-t.lead)<.00001&&Math.abs(n.b-o.b-t.lead)<.00001;
  }));
}
function synthesize(data){
  const {notes,tempo,num,den,variable,seconds}=data;
  const rate=24000;
  const duration=Math.max(seconds,...notes.map(n=>n.b))+.28;
  const buffer=new AudioBuffer({numberOfChannels:1,length:Math.ceil(rate*duration),sampleRate:rate});
  const pcm=buffer.getChannelData(0);
  // A small plucked-tone preview. One voice per supplied note, preserving its
  // onset, pitch, velocity and key-up time. No generated backing or extra notes.
  const table=new Float32Array(4096);
  for(let i=0;i<table.length;i++)table[i]=Math.sin(i*2*Math.PI/4096);
  for(const n of notes){
    const start=Math.round(n.a*rate),gate=Math.round((n.b-n.a)*rate);
    const count=Math.min(gate+Math.round(.18*rate),rate*8,pcm.length-start);
    const freq=440*2**((n.n-69)/12);
    let phase=0,mod=1,amp=.65*(n.vel/127)**1.4;
    const harmonic=freq<rate/6,attack=Math.min(120,Math.ceil(gate*.25));
    const omega=freq*4096/rate;
    for(let i=0;i<count;i++){
      pcm[start+i]+=(table[phase&4095]+(harmonic?mod*(.44*table[(phase*2)&4095]+.18*table[(phase*3)&4095]):0))*amp*Math.min(1,i/attack);
      phase+=omega;mod*=.99964;amp*=i<gate?.999977:.99845;
    }
  }
  const peaks=new Float32Array(4000);
  let max=0;
  for(let i=0;i<pcm.length;i++){
    const k=Math.floor(i*4000/pcm.length);peaks[k]=Math.max(peaks[k],Math.abs(pcm[i]));max=Math.max(max,peaks[k]);
  }
  for(let i=0;i<pcm.length;i++)pcm[i]*=.76/Math.max(.01,max);
  for(let i=0;i<4000;i++)peaks[i]*=255/Math.max(.01,max);
  const lo=Math.min(...notes.map(n=>n.n)),hi=Math.max(...notes.map(n=>n.n));
  const margin=Math.max(2,Math.ceil((13-(hi-lo))/2));
  return {buffer,notes,peaks,lo:Math.max(0,lo-margin),hi:Math.min(127,hi+margin),length:duration,
    end:duration,lead:0,imported:true,variable,num,den,tempo};
}
const originalDetails=document.querySelector('.details').innerHTML;
let lastVersion=version,loadNumber=0;
function switchScene(data,name){
  pause();
  if(!track.imported)lastVersion=version;
  version=data?-1:lastVersion;track=data||takes[version];
  selection=null;loop=false;snap=!track.variable;met=false;follow=true;
  meter=data&&!data.variable?data.num:4;
  beat=data&&!data.variable?data.tempo/1e6:60/135;
  bar=beat*meter;step=beat/2;
  span=Math.min(defaultBars()*bar,track.length);cursor=0;clampView(data?0:-bar);
  document.querySelector('h1').textContent=name||'Upright Bass';
  document.title=(name||'Upright Bass')+' · Bassroom';
  document.querySelector('.switch').hidden=!!data;
  document.querySelector('.analysis').hidden=!!data;
  document.querySelector('.menuAnchor').hidden=!!data;
  $('return').hidden=!data;
  $('snap').disabled=$('met').disabled=!!track.variable;
  $('met').title=track.variable?'变速或特殊节拍使用时间轴':'节拍器（M）';
  document.querySelector('.details').innerHTML=data?
    '<span>合成试听</span><b></b><span>'+(data.variable?'原曲时间轴':Math.round(60/beat)+' BPM</span><b></b><span>'+meter+'/4')+'</span><b></b><span>'+data.notes.length+' 个音符</span>':originalDetails;
  update();draw();
}
async function loadMidi(file){
  if(!file)return;
  const seq=++loadNumber;
  try{
    if(file.size>2*1024*1024||!file.name.match(/\.midi?$/i))throw Error('请选择 2 MB 以内的 .mid 或 .midi 文件。');
    const data=readNotes(new Uint8Array(await file.arrayBuffer()));
    if(seq!==loadNumber)return;
    const match=[32,33].includes(data.program)?recognize(data.notes):-1;
    if(match>=0){
      if(track.imported)switchScene(null);
      useTake(match);
      await selectTone(data.program===33?(tone||1):0);
      if(seq!==loadNumber)return;
      notify('已匹配 '+takeNames[match]+' · '+timbres[tone].label);return;
    }
    const take=synthesize(data);
    switchScene(take,file.name.replace(/\.midi?$/i,''));
    notify('仅在本机合成试听，未更改文件。');
  }catch(error){notify(error instanceof Error?error.message:'无法读取这个 MIDI 文件。',4000)}
}
$('openMidi').onclick=()=>$('inputFile').click();
$('inputFile').onchange=e=>{loadMidi(e.target.files[0]);e.target.value=''};
$('return').onclick=()=>switchScene(null);
window.addEventListener('dragover',e=>{e.preventDefault();$('dropZone').hidden=false});
window.addEventListener('dragleave',e=>{if(!e.relatedTarget)$('dropZone').hidden=true});
window.addEventListener('drop',e=>{e.preventDefault();$('dropZone').hidden=true;loadMidi(e.dataTransfer.files[0])});
