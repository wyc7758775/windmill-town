import { spawn } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const [,, url, out, waitMs='12000'] = process.argv;
const EDGE='/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge';
const port=9333;
const p=spawn(EDGE,['--headless=new','--user-data-dir=/tmp/wt_x/prof2','--no-first-run','--disable-component-update','--use-angle=swiftshader','--enable-unsafe-swiftshader','--window-size=1600,1000',`--remote-debugging-port=${port}`,'about:blank'],{stdio:'ignore'});
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
let targets;
for(let i=0;i<60;i++){try{targets=await (await fetch(`http://127.0.0.1:${port}/json`)).json();if(targets.find(t=>t.type==='page'))break;}catch{}await sleep(500);}
const page=targets.find(t=>t.type==='page');
const ws=new WebSocket(page.webSocketDebuggerUrl);
await new Promise(r=>ws.onopen=r);ws.onclose=e=>{console.log('WS CLOSED',e.code,e.reason);process.exit(3);};ws.onerror=e=>console.log('WS ERR',e.message);
let id=0;const pending=new Map();
ws.onmessage=e=>{const m=JSON.parse(e.data);if(m.id&&pending.has(m.id)){pending.get(m.id)(m);pending.delete(m.id);}};
const send=(method,params={})=>new Promise(r=>{const i=++id;pending.set(i,r);ws.send(JSON.stringify({id:i,method,params}));});
await send('Page.enable');await send('Runtime.enable');
await send('Page.navigate',{url});
await sleep(+waitMs);
const ev=async expr=>{const r=await send('Runtime.evaluate',{expression:expr,returnByValue:true,awaitPromise:true});if(r.result.exceptionDetails)throw new Error(JSON.stringify(r.result.exceptionDetails).slice(0,800));return r.result.result.value;};
console.log('scene nodes',await ev('window.__sceneN'));
const n=await ev('(window.__dumpStr=window.__export()).length');
console.log('json length',n);
const parts=[];const C=2_000_000;
for(let i=0;i<n;i+=C){let v;try{v=await ev("window.__dumpStr.slice("+i+","+(i+C)+")");}catch(e){console.log("ERR",i,e.message);process.exit(2);}parts.push(v);if(i%40000000===0)console.log("got",i,typeof v);}
writeFileSync(out,parts.join(''));
if(process.argv[5]){const shot=await send('Page.captureScreenshot',{format:'png'});writeFileSync(process.argv[5],Buffer.from(shot.result.data,'base64'));}
ws.close();p.kill('SIGKILL');process.exit(0);
