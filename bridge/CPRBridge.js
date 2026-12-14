import { world, system } from '@minecraft/server';
import { http, HttpRequest, HttpHeader, HttpRequestMethod } from '@minecraft/server-net';
import { bridgeConfig as cfg } from './CPRBridgeConfig.js';
import { getGameMode, getHealth, getInventory, getEquipment } from './utilities/playerInfo.js';
import { getStats, getTimeline, getPvpBanned, setPvpBanned, getItemLimits, setItemLimits } from './utilities/store.js';
import { allEvents } from './pulse/engine.js';

let token='', expires=0, busy=false, signing=null;
const queue=[];
async function req(url,method,body){
  const r=new HttpRequest(url);r.method=HttpRequestMethod[method];
  r.headers=[new HttpHeader('Content-Type','application/json')];
  if(body!==undefined)r.body=JSON.stringify(body);
  const result=await http.request(r);
  if(result.status<200||result.status>=300)throw Error('HTTP '+result.status);
  return JSON.parse(result.body);
}
async function auth(){
  if(Date.now()<expires&&token)return;
  if(signing)return signing;
  signing=(async()=>{const d=await req('https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key='+encodeURIComponent(cfg.apiKey),'Post',{email:cfg.email,password:cfg.password,returnSecureToken:true});if(d.localId!==cfg.uid)throw Error('Bridge UID mismatch');token=d.idToken;expires=Date.now()+(Number(d.expiresIn)-90)*1000;})();
  try{await signing;}finally{signing=null;}
}
async function db(path,method='Get',body,query=''){
  await auth();return req(cfg.databaseUrl.replace(/\/$/,'')+'/cpr/'+path+'.json?auth='+encodeURIComponent(token)+query,method,body);
}
function clean(s){return String(s??'').replace(/§./g,'').slice(0,500);}
function snapshot(){
  const players=world.getPlayers().map(p=>({name:p.name,x:Math.round(p.location.x),y:Math.round(p.location.y),z:Math.round(p.location.z),dimension:p.dimension.id,mode:getGameMode(p),health:getHealth(p),equipment:getEquipment(p)||'',inventory:getInventory(p).replace(/<\/?b>/g,''),stats:getStats(p.name),timeline:getTimeline(p.name).slice(-15)}));
  return {at:{'.sv':'timestamp'},players,events:allEvents().slice(-30),protection:{pvp:getPvpBanned(),items:getItemLimits()}};
}
function execute(job){
  const text=clean(job.text).trim();if(!text)throw Error('Empty input');
  switch(job.kind){
    case 'chat': world.sendMessage('[CPR] '+text);queue.push({name:'CPR Admin',text,at:{'.sv':'timestamp'}});return 'Sent';
    case 'announce':world.sendMessage('[CPR ANNOUNCEMENT] '+text);return 'Sent';
    case 'command':{const r=world.getDimension('minecraft:overworld').runCommand(text.replace(/^\//,''));return 'successCount: '+r.successCount;}
    case 'pvpban':case 'pvpunban':{const set=new Set(getPvpBanned());if(job.kind==='pvpban')set.add(text);else set.delete(text);setPvpBanned([...set]);return 'Updated';}
    case 'limit':case 'unlimit':{const [item,count]=text.split(/\s+/);if(!/^(minecraft:)?[a-z0-9_]+$/.test(item))throw Error('Invalid item');const id=item.replace(/^minecraft:/,'');const limits=getItemLimits();if(job.kind==='limit'){if(!/^\d+$/.test(count||'')||Number(count)>100000)throw Error('Invalid count');limits.global[id]=Number(count);}else delete limits.global[id];setItemLimits(limits);return 'Updated';}
    default:throw Error('Unknown action');
  }
}
async function cycle(){
  if(busy||cfg.apiKey==='REPLACE_ME')return;busy=true;
  try{
    await db('snapshot','Put',snapshot());
    for(let i=0;i<10&&queue.length;i++){await db('gameChat','Post',queue[0]);queue.shift();}
    const jobs=await db('jobs','Get',undefined,'&orderBy=%22state%22&equalTo=%22pending%22&limitToFirst=10');
    for(const [id,j] of Object.entries(jobs||{})){
      if(j.state!=='pending')continue;
      // Claim before execution. Never automatically replay an uncertain operation.
      await db('jobs/'+id,'Put',{...j,state:'running'});
      let state='failed',result='Expired or unauthorized';
      try{if(Date.now()-j.at>120000||Date.now()-j.at< -60000)throw Error('Expired');if(await db('roles/'+j.uid)!=='admin')throw Error('Admin permission revoked');result=execute(j);state='done';}catch(e){result=clean(e.message||e);}
      await db('jobs/'+id,'Put',{...j,state,result,finished:{'.sv':'timestamp'}});
    }
  }catch(e){console.warn('[CPR Bridge] '+String(e.message||e));}finally{busy=false;}
}
world.afterEvents.chatSend.subscribe(e=>{if(queue.length>=100)queue.shift();queue.push({name:clean(e.sender.name),text:clean(e.message),at:{'.sv':'timestamp'}});});
system.runInterval(()=>{cycle();},100);
