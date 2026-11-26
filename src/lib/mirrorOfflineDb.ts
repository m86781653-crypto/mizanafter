/**
 * تخزين دائم للعمل الميداني بدون إنترنت (IndexedDB).
 * الطابور والصور بيانات حرجة: فشل الكتابة إليها يُعاد للمتصل ولا يُخفى.
 */
const DB_NAME = "mizan-offline";
const DB_VERSION = 2;
const OWNER_INDEX = "ownerUserId";
export const STORE_QUEUE = "queue";
export const STORE_BLOBS = "blobs";
export const STORE_CACHE = "cache";
let dbPromise: Promise<IDBDatabase> | null = null;

export function idbAvailable(): boolean { return typeof indexedDB !== "undefined"; }
function openDb(): Promise<IDBDatabase> {
  if (!idbAvailable()) return Promise.reject(new Error("IndexedDB غير متاح"));
  if (!dbPromise) dbPromise = new Promise((resolve,reject)=>{
    const req=indexedDB.open(DB_NAME,DB_VERSION);
    req.onupgradeneeded=()=>{const db=req.result;if(!db.objectStoreNames.contains(STORE_QUEUE))db.createObjectStore(STORE_QUEUE,{keyPath:"clientId"});if(!db.objectStoreNames.contains(STORE_BLOBS))db.createObjectStore(STORE_BLOBS);if(!db.objectStoreNames.contains(STORE_CACHE))db.createObjectStore(STORE_CACHE);};
    req.onupgradeneeded=()=>{const db=req.result;if(!db.objectStoreNames.contains(STORE_QUEUE))db.createObjectStore(STORE_QUEUE,{keyPath:"clientId"});if(!db.objectStoreNames.contains(STORE_BLOBS))db.createObjectStore(STORE_BLOBS);if(!db.objectStoreNames.contains(STORE_CACHE))db.createObjectStore(STORE_CACHE);const queue=req.transaction?.objectStore(STORE_QUEUE);if(queue&&!queue.indexNames.contains(OWNER_INDEX))queue.createIndex(OWNER_INDEX,OWNER_INDEX,{unique:false});};
    req.onsuccess=()=>{const db=req.result;db.onversionchange=()=>{db.close();dbPromise=null;};resolve(db);};
    req.onblocked=()=>reject(new Error("MIZAN_OFFLINE_DB_UPGRADE_BLOCKED"));
    req.onerror=()=>reject(req.error??new Error("تعذّر فتح قاعدة البيانات المحلية"));
  });
  return dbPromise;
}
function tx<T>(store:string,mode:IDBTransactionMode,fn:(s:IDBObjectStore)=>IDBRequest<T>):Promise<T>{
  return openDb().then(db=>new Promise<T>((resolve,reject)=>{
    const transaction=db.transaction(store,mode);
    const request=fn(transaction.objectStore(store));
    let result:T;
    let requestSucceeded=false;
    request.onsuccess=()=>{result=request.result;requestSucceeded=true;};
    request.onerror=()=>reject(request.error??new Error("عملية تخزين محلي فاشلة"));
    transaction.oncomplete=()=>{
      if(!requestSucceeded){reject(new Error("اكتملت معاملة التخزين دون نتيجة للطلب"));return;}
      resolve(result);
    };
    transaction.onerror=()=>reject(transaction.error??new Error("فشلت معاملة التخزين المحلي"));
    transaction.onabort=()=>reject(transaction.error??new Error("أُلغيت معاملة التخزين المحلي"));
  }));
}
export async function idbGet<T>(store:string,key:IDBValidKey):Promise<T|undefined>{try{return(await tx<T>(store,"readonly",s=>s.get(key) as IDBRequest<T>))??undefined;}catch{return undefined;}}
/** Critical evidence reads must preserve IndexedDB errors instead of conflating them with a missing blob. */
export async function idbGetStrict<T>(store:string,key:IDBValidKey):Promise<T|undefined>{return(await tx<T>(store,"readonly",s=>s.get(key) as IDBRequest<T>))??undefined;}
export async function idbGetAll<T>(store:string):Promise<T[]>{return (await tx<T[]>(store,"readonly",s=>s.getAll() as IDBRequest<T[]>))??[];}
/** الكتابة الحرجة لا تُخفي QuotaExceededError أو فشل IndexedDB. */
export async function idbPut(store:string,value:unknown,key?:IDBValidKey):Promise<void>{await tx(store,"readwrite",s=>key===undefined?s.put(value as never):s.put(value as never,key));}
export async function idbDelete(store:string,key:IDBValidKey):Promise<void>{try{await tx(store,"readwrite",s=>s.delete(key));}catch{ /* حذف التنظيف best-effort */ }}

/**
 * يحفظ القراءة والصورة الأصلية في معاملة واحدة حتى لا يبقى طابور بلا صورة
 * أو صورة بلا قراءة إذا انقطعت الكتابة في منتصف العملية.
 */
export async function idbPutQueueWithPhoto<T extends {clientId:string}>(queueValue:T,photo:Blob):Promise<void>{
  await openDb().then(db=>new Promise<void>((resolve,reject)=>{
    const t=db.transaction([STORE_QUEUE,STORE_BLOBS],"readwrite");
    t.objectStore(STORE_QUEUE).put(queueValue as never);
    t.objectStore(STORE_BLOBS).put(photo,queueValue.clientId);
    t.oncomplete=()=>resolve();
    t.onerror=()=>reject(t.error??new Error("فشلت معاملة حفظ القراءة والصورة"));
    t.onabort=()=>reject(t.error??new Error("أُلغيت معاملة حفظ القراءة والصورة"));
  }));
}


/** Read only rows explicitly owned by the authenticated user. Legacy rows without ownerUserId remain untouched and invisible here. */
export async function idbGetAllOwnedQueue<T>(ownerUserId:string):Promise<T[]>{
  return openDb().then(db=>new Promise<T[]>((resolve,reject)=>{
    const transaction=db.transaction(STORE_QUEUE,"readonly");
    const request=transaction.objectStore(STORE_QUEUE).index(OWNER_INDEX).getAll(IDBKeyRange.only(ownerUserId));
    request.onsuccess=()=>resolve((request.result??[]) as T[]);
    request.onerror=()=>reject(request.error??new Error("MIZAN_OFFLINE_QUEUE_READ_FAILED"));
    transaction.onerror=()=>reject(transaction.error??new Error("MIZAN_OFFLINE_QUEUE_READ_FAILED"));
    transaction.onabort=()=>reject(transaction.error??new Error("MIZAN_OFFLINE_QUEUE_READ_ABORTED"));
  }));
}

/** Add-only queue persistence prevents an existing key (including another user's key) from being overwritten. */
export async function idbAddQueue<T extends {clientId:string;ownerUserId:string}>(value:T):Promise<void>{
  await openDb().then(db=>new Promise<void>((resolve,reject)=>{
    const transaction=db.transaction(STORE_QUEUE,"readwrite");
    transaction.objectStore(STORE_QUEUE).add(value as never);
    transaction.oncomplete=()=>resolve();
    transaction.onerror=()=>reject(transaction.error??new Error("MIZAN_OFFLINE_QUEUE_ADD_FAILED"));
    transaction.onabort=()=>reject(transaction.error??new Error("MIZAN_OFFLINE_QUEUE_ADD_ABORTED"));
  }));
}

/** Queue row and photo are committed atomically; add() never replaces an existing capture. */
export async function idbAddQueueWithPhoto<T extends {clientId:string;ownerUserId:string}>(value:T,photo:Blob):Promise<void>{
  await openDb().then(db=>new Promise<void>((resolve,reject)=>{
    const transaction=db.transaction([STORE_QUEUE,STORE_BLOBS],"readwrite");
    transaction.objectStore(STORE_QUEUE).add(value as never);
    transaction.objectStore(STORE_BLOBS).put(photo,value.clientId);
    transaction.oncomplete=()=>resolve();
    transaction.onerror=()=>reject(transaction.error??new Error("MIZAN_OFFLINE_QUEUE_PHOTO_ADD_FAILED"));
    transaction.onabort=()=>reject(transaction.error??new Error("MIZAN_OFFLINE_QUEUE_PHOTO_ADD_ABORTED"));
  }));
}

/** Update only an existing row whose immutable owner binding matches. */
export async function idbPutQueueIfOwned<T extends {clientId:string;ownerUserId?:string}>(value:T,ownerUserId:string):Promise<void>{
  await openDb().then(db=>new Promise<void>((resolve,reject)=>{
    const transaction=db.transaction(STORE_QUEUE,"readwrite");
    const store=transaction.objectStore(STORE_QUEUE);
    const request=store.get(value.clientId);
    let rejected=false;
    request.onsuccess=()=>{
      const existing=request.result as {ownerUserId?:string}|undefined;
      if(!existing||existing.ownerUserId!==ownerUserId||value.ownerUserId!==ownerUserId){
        rejected=true;
        try{transaction.abort();}catch{/* transaction already inactive */}
        reject(new Error("MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH"));
        return;
      }
      store.put(value as never);
    };
    request.onerror=()=>reject(request.error??new Error("MIZAN_OFFLINE_QUEUE_READ_FAILED"));
    transaction.oncomplete=()=>{if(!rejected)resolve();};
    transaction.onerror=()=>{if(!rejected)reject(transaction.error??new Error("MIZAN_OFFLINE_QUEUE_UPDATE_FAILED"));};
    transaction.onabort=()=>{if(!rejected)reject(transaction.error??new Error("MIZAN_OFFLINE_QUEUE_UPDATE_ABORTED"));};
  }));
}

/** Delete evidence only while the corresponding queue record still belongs to the same user. */
export async function idbDeleteQueuePhotoIfOwned(clientId:string,ownerUserId:string):Promise<void>{
  await openDb().then(db=>new Promise<void>((resolve,reject)=>{
    const transaction=db.transaction([STORE_QUEUE,STORE_BLOBS],"readwrite");
    const request=transaction.objectStore(STORE_QUEUE).get(clientId);
    let rejected=false;
    request.onsuccess=()=>{
      const existing=request.result as {ownerUserId?:string}|undefined;
      if(!existing||existing.ownerUserId!==ownerUserId){
        rejected=true;
        try{transaction.abort();}catch{/* transaction already inactive */}
        reject(new Error("MIZAN_OFFLINE_QUEUE_OWNER_MISMATCH"));
        return;
      }
      transaction.objectStore(STORE_BLOBS).delete(clientId);
    };
    request.onerror=()=>reject(request.error??new Error("MIZAN_OFFLINE_QUEUE_READ_FAILED"));
    transaction.oncomplete=()=>{if(!rejected)resolve();};
    transaction.onerror=()=>{if(!rejected)reject(transaction.error??new Error("MIZAN_OFFLINE_QUEUE_PHOTO_DELETE_FAILED"));};
    transaction.onabort=()=>{if(!rejected)reject(transaction.error??new Error("MIZAN_OFFLINE_QUEUE_PHOTO_DELETE_ABORTED"));};
  }));
}

export async function requestPersistentStorage():Promise<boolean>{try{if(typeof navigator==="undefined"||!navigator.storage?.persist)return false;if(await navigator.storage.persisted?.())return true;return await navigator.storage.persist();}catch{return false;}}

export interface FieldSnapshot<T=unknown>{savedAt:string;data:T;}
export async function saveFieldCache<T>(key:string,data:T):Promise<void>{await idbPut(STORE_CACHE,{savedAt:new Date().toISOString(),data} satisfies FieldSnapshot<T>,key);}
export async function readFieldCache<T>(key:string):Promise<FieldSnapshot<T>|undefined>{return idbGet<FieldSnapshot<T>>(STORE_CACHE,key);}

export interface ReadingDraft{customerId:string|null;meterId:string|null;current:string;readingDate:string;lat?:number;lng?:number;accuracy?:number;hasPhoto?:boolean;photoType?:string;savedAt:string;}
const draftKey=(tenantId:string)=>`draft:reading:${tenantId}`;
const draftBlobKey=(tenantId:string)=>`draft-photo:${tenantId}`;
export async function saveReadingDraft(tenantId:string,draft:Omit<ReadingDraft,"savedAt">,photo?:Blob|null):Promise<void>{await idbPut(STORE_CACHE,{...draft,savedAt:new Date().toISOString()} satisfies ReadingDraft,draftKey(tenantId));if(photo)await idbPut(STORE_BLOBS,photo,draftBlobKey(tenantId));else await idbDelete(STORE_BLOBS,draftBlobKey(tenantId));}
export async function readReadingDraft(tenantId:string):Promise<{draft:ReadingDraft;photo?:Blob}|undefined>{const draft=await idbGet<ReadingDraft>(STORE_CACHE,draftKey(tenantId));if(!draft)return undefined;const photo=draft.hasPhoto?await idbGet<Blob>(STORE_BLOBS,draftBlobKey(tenantId)):undefined;return{draft,photo};}
export async function clearReadingDraft(tenantId:string):Promise<void>{await idbDelete(STORE_CACHE,draftKey(tenantId));await idbDelete(STORE_BLOBS,draftBlobKey(tenantId));}
