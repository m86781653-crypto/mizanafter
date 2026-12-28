// Node 24, playwright-core 1.66.1, from repository root. Disposable local profile.
import { chromium } from 'playwright-core'
import { mkdtempSync, readFileSync } from 'node:fs'
import { stripTypeScriptTypes } from 'node:module'
import assert from 'node:assert/strict'
const profile=mkdtempSync('/tmp/mizan-synthetic-')
const code=stripTypeScriptTypes(readFileSync('src/lib/productionOfflineDb.ts','utf8'))
for (const phase of ['write','resume','verify']) {
 const ctx=await chromium.launchPersistentContext(profile,{executablePath:'/usr/bin/chromium',serviceWorkers:'block'})
 try {
  const page=ctx.pages()[0]
  await page.route('**/*',r=>r.request().url()==='http://localhost/db'
    ?r.fulfill({contentType:'text/javascript',body:code})
    :r.fulfill({contentType:'text/html',body:'<!doctype html>'}))
  await page.goto('http://localhost/')
  const result=await page.evaluate(async phase=>{
   const db=await import('/db')
   const scope={owner_user_id:'a',project_id:'p'}
   const canvas=document.createElement('canvas')
   canvas.width=canvas.height=8
   const imageFor=i=>{
    const brush=canvas.getContext('2d')
    brush.fillStyle='rgb('+i%256+','+Math.floor(i/256)+',50)'
    brush.fillRect(0,0,8,8)
    return new Promise(resolve=>canvas.toBlob(resolve,'image/png'))
   }
   const hash=async blob=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',await blob.arrayBuffer()))).map(x=>x.toString(16).padStart(2,'0')).join('')

   const row=(i,evidence_sha256)=>({...scope,client_capture_id:'c'+i,evidence_sha256,extension:'png',meter_id:'m'+i,pump_id:'p'+i,cycle_id:null,phase:'start',device_captured_at:'2024-02-29T00:00:00Z',reading_value:i,detected_serial:'s'+i,ai_confidence:0.99,gps:{lat:null,lng:null,accuracy:null}})
   const list=()=>db.listProductionCaptures(scope)
   const start=performance.now()
   if(phase==='write'){
    for(const n of [32,96,384]){
     const offset=(await list()).length
     await Promise.all(Array.from({length:n},async (_,i)=>{
      const image=await imageFor(offset+i)
      return db.addProductionCapture(row(offset+i,await hash(image)),image)
     }))
    }
    await db.recordProductionOutcome(scope,'c0',{status:'unresolved'})
   }
   const rows=await list()
   if(phase==='resume'){
    if(new Set(rows.map(r=>r.evidence_sha256)).size!==512)throw Error("distinct photos")
    const valid=await Promise.all(rows.map(async r=>{
     const photo=await db.readProductionEvidence(scope,r.client_capture_id)
     return r.client_capture_id==='c'+r.reading_value && (await hash(photo))===r.evidence_sha256 && r.evidence_sha256===await hash(await imageFor(r.reading_value))
    }))
    if(!valid.every(Boolean)||new Set(rows.map(r=>r.reading_value)).size!==512)throw Error('pairing')
    await db.recordProductionOutcome(scope,'c0',{status:'synced',result:{reading_id:'r',cycle_id:'y',production_m3:0}})
    await db.deleteSyncedProductionPhoto(scope,'c0')
    await db.recordProductionOutcome(scope,'c1',{status:'conflict_review'})
    await db.recordProductionOutcome(scope,'c2',{status:'rejected_durable'})
   }
   if(phase==='verify'){
    const keys=await new Promise((resolve,reject)=>{
     const req=indexedDB.open('mizan-production-offline',1)
     req.onerror=()=>reject(req.error)
     req.onsuccess=()=>{
      const query=req.result.transaction('photos').objectStore('photos').getAllKeys()
      query.onerror=()=>reject(query.error)
      query.onsuccess=()=>{req.result.close();resolve(query.result)}
     }
    })
    if(keys.length!==511||keys.includes('c0')||rows.some(r=>r.status!=='synced'&&!keys.includes(r.client_capture_id)))throw Error('photo retention')
   }
   return {ms:Math.round(performance.now()-start),count:rows.length,pending:rows.filter(r=>r.status==='pending').length,first:[0,1,2].map(i=>rows.find(r=>r.client_capture_id==='c'+i).status),zero:rows.find(r=>r.client_capture_id==='c0').result?.production_m3}
  },phase)
  console.log(phase,result)
  assert.equal(result.count,512)
  assert.equal(result.pending,phase==='verify'?509:511)
  assert.deepEqual(result.first,phase==='verify'?['synced','conflict_review','rejected_durable']:['unresolved','pending','pending'])
  if(phase==='verify')assert.equal(result.zero,0)
 }finally{await ctx.close()}
}
