// Copy beside playwright-core 1.66.1 and run from the repository root.
import {chromium} from 'playwright-core'
import {readFileSync} from 'node:fs'
import {stripTypeScriptTypes} from 'node:module'
import assert from 'node:assert/strict'
const browser=await chromium.launch({executablePath:'/usr/bin/chromium'})
try {
 const p=await browser.newPage({timezoneId:'America/New_York',serviceWorkers:'block'})
 const modules=['reading-governance','mrxOfflineQueue','page-access','report-export','report-utils']
 await p.route('**/*',r=>{
   const path=new URL(r.request().url()).pathname.slice(1)
   if(!path)return r.fulfill({contentType:'text/html',body:'<!doctype html>'})
   if(!modules.includes(path))return r.abort()
   const body=stripTypeScriptTypes(readFileSync('src/lib/'+path+'.ts','utf8'))
     .replace("import { supabase } from '@/lib/supabase';","const supabase=globalThis.fixture;")
   return r.fulfill({contentType:'text/javascript',body})
 })
 await p.goto('http://localhost/')
 const init=()=>p.evaluate(async()=>{
   window.id='a'; window.calls=[]
   window.fixture={auth:{getSession:async()=>({data:{session:{user:{id}}}}),getUser:async()=>({data:{user:{id}}})},
     rpc:async(name,args)=>{calls.push([name,args.p_client_capture_id,args.p_reading_value])
       if(window.down)throw Error('network')
       return {data:{}}}}
   window.q=await import('/mrxOfflineQueue')
 })
 await init()
 const n=128
 await p.evaluate(async n=>{
   await Promise.all(Array.from({length:n},(_,i)=>q.queueMRXCapture({client_capture_id:'c'+i,project_id:'p',meter_id:'m'+i,reading_value:i,reading_date:'2024-02-29',reading_method:'manual'})))
 },n)
 await p.reload();await init()
 assert.equal(await p.evaluate(async()=> (await q.listPendingMRXCaptures()).length),n)
 assert.equal(await p.evaluate(async()=>{window.id='b';return (await q.listPendingMRXCaptures()).length}),0)
 await p.evaluate(()=>{window.id='a';window.down=true})
 await p.context().setOffline(true)
 const sync=()=>p.evaluate(()=>q.syncPendingMRXCaptures())
 assert.deepEqual(await sync(),{synced:0,failed:0})
 await p.context().setOffline(false)
 assert.deepEqual(await sync(),{synced:0,failed:n})
 assert.equal(await p.evaluate(async()=> (await q.listPendingMRXCaptures()).filter(c=>c.retry_count===1&&c.retry_at).length),n)
 assert.deepEqual(await sync(),{synced:0,failed:0})
 await p.evaluate(()=>{window.down=false;const now=Date.now(); Date.now=()=>now+31000})
 const t=performance.now()
 assert.deepEqual(await sync(),{synced:n,failed:0})
 console.log(browser.version(),'recovery ms',Math.round(performance.now()-t))
 const calls=await p.evaluate(()=>window.calls)
 const expected=Array.from({length:n},(_,i)=>['mrx_capture_meter_reading','c'+i,i]).sort()
 assert.deepEqual(calls,[...expected,...expected])
 assert.equal(await p.evaluate(async()=> (await q.listPendingMRXCaptures()).length),0)
 const download=p.waitForEvent('download',{timeout:5000})
 const dates=await p.evaluate(async()=>{
   const u=await import('/report-utils'),e=await import('/report-export')
   const date='2024-02-29'
   e.downloadReport({project_id:'p',period_start:date,period_end_exclusive:u.getExclusiveDateEnd(date)},'sample','csv',u.serializeCsv([['عدن','a,"b"',null],['＝1',-2,0]]))
   return [u.getYemenBusinessDate(new Date('2024-02-29T20:59:59.999Z')),u.getYemenBusinessDate(new Date('2024-02-29T21:00:00Z'))]
 })
 assert.deepEqual(dates,['2024-02-29','2024-03-01'])
 const file=await download
 assert.equal(file.suggestedFilename(),'sample_p_2024-02-29_until_2024-03-01.csv')
 assert.equal(readFileSync(await file.path(),'utf8'),'\ufeff"عدن","a,""b""",""\r\n"\'＝1","-2","0"')
 console.log('PASS')
} finally {await browser.close()}
