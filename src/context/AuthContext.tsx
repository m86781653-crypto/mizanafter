import { createContext, useContext, useState, useEffect, useCallback, useRef, type ReactNode } from 'react';
import type { Session, User } from '@supabase/supabase-js';
import { supabase } from '@/lib/supabase';
import { permissionCacheKey, readCachedPermissions } from '@/lib/permissionCache';
import type { Profile, UserRole } from '@/types';

interface AuthContextValue { permissions: string[]; permissionsLoaded: boolean; hasPermission: (code: string) => boolean; session: Session|null; user: User|null; profile: Profile|null; loading: boolean; signIn:(email:string,password:string)=>Promise<{error:string|null}>; requestPasswordReset:(email:string)=>Promise<{error:string|null}>; updatePassword:(password:string)=>Promise<{error:string|null}>; signOut:()=>Promise<void>; refreshProfile:()=>Promise<void>; }
const AuthContext=createContext<AuthContextValue|undefined>(undefined);
export const roleLabels:Record<UserRole,string>={platform_admin:'مدير المنصة',central_governance:'حوكمة هيئة مياه الريف',project_manager:'مدير المشروع',tenant_manager:'دور انتقالي',operations_officer:'مسؤول العمليات',operations_maintenance:'مسؤول التشغيل والصيانة',meter_reader:'قارئ العدادات',collection_officer:'المحصل',maintenance_officer:'مسؤول الصيانة',technician:'فني',data_exception_officer:'مسؤول استثناءات البيانات',viewer:'عرض فقط'};
const PROFILE_LOAD_TIMEOUT_MS=10000, SIGN_IN_TIMEOUT_MS=15000, PASSWORD_RESET_TIMEOUT_MS=15000;
async function withTimeout<T>(promise:PromiseLike<T>,timeoutMs:number):Promise<T>{let timer:ReturnType<typeof setTimeout>|undefined;try{return await Promise.race([promise,new Promise<T>((_,reject)=>{timer=setTimeout(()=>reject(new Error('REQUEST_TIMEOUT')),timeoutMs)})])}finally{if(timer)clearTimeout(timer)}}
export function AuthProvider({children}:{children:ReactNode}){
 const [session,setSession]=useState<Session|null>(null),[user,setUser]=useState<User|null>(null),[profile,setProfile]=useState<Profile|null>(null),[loading,setLoading]=useState(true);
 const [permissions, setPermissions] = useState<string[]>([]);
 const [permissionsLoaded, setPermissionsLoaded] = useState(false);
 const [permissionScope, setPermissionScope] = useState<string | null>(null);
 const profileId = profile?.id === user?.id ? profile?.id : undefined;
 const role = profile?.role;
 const scope = profileId && role ? `${profileId}:${role}` : null;
 const hasPermission = useCallback((code: string) =>
   scope !== null && scope === permissionScope && permissions.includes(code), [scope, permissionScope, permissions]);

 useEffect(() => {
   setPermissions([]);
   setPermissionsLoaded(false);
   setPermissionScope(null);
   if (!profileId || !role || !scope) return;
   let active = true;
   const cached = readCachedPermissions(profileId);
   setPermissions(cached ?? []);
   setPermissionScope(scope);
   if (cached !== null) setPermissionsLoaded(true);

   async function loadPermissions(id: string, roleCode: string) {
     try {
       const result = await withTimeout(
         supabase.from('mizan_role_permissions').select('permission_code').eq('role_code', roleCode),
         PROFILE_LOAD_TIMEOUT_MS,
       );
       if (!active) return;
       if (result.error) {
         if (result.status !== 0 && result.status < 500 && ![408, 429].includes(result.status)) {
           setPermissions([]);
           try { localStorage.setItem(permissionCacheKey(id), '[]'); } catch { /* Storage may be unavailable. */ }
         }
         return;
       }
       if (!Array.isArray(result.data) || !result.data.every(row => typeof row?.permission_code === 'string' && row.permission_code.trim())) {
         setPermissions([]);
         try { localStorage.setItem(permissionCacheKey(id), '[]'); } catch { /* Storage may be unavailable. */ }
         return;
       }
       const codes = result.data.map(row => row.permission_code);
       setPermissions(codes);
       try { localStorage.setItem(permissionCacheKey(id), JSON.stringify(codes)); } catch { /* Storage may be unavailable. */ }
     } catch {
       // An offline or timed-out request keeps only the validated cache.
     } finally {
       if (active) setPermissionsLoaded(true);
     }
   }
   void loadPermissions(profileId, role);
   return () => { active = false; };
 }, [profileId, role, scope]);

 const signingInRef=useRef(false),bootstrapReadyRef=useRef(false),profileGenerationRef=useRef(0),activeUserIdRef=useRef<string|null>(null);
 const fetchProfile=async(uid:string,userOverride?:User)=>{const currentUser=userOverride??user;try{const profileResult=await withTimeout(supabase.from('profiles').select('*').eq('id',uid).maybeSingle(),PROFILE_LOAD_TIMEOUT_MS);let {data}=profileResult;const {error}=profileResult;if(error){console.error('Failed to load profile:',error.message);return null}if(!data&&currentUser?.user_metadata?.onboarding_token){const {error:claimError}=await withTimeout(supabase.rpc('mizan_claim_subtenant_user_slot',{p_onboarding_token:currentUser.user_metadata.onboarding_token}),PROFILE_LOAD_TIMEOUT_MS);if(!claimError){await withTimeout(supabase.auth.updateUser({data:{onboarding_token:null}}),PROFILE_LOAD_TIMEOUT_MS);data=(await withTimeout(supabase.from('profiles').select('*').eq('id',uid).maybeSingle(),PROFILE_LOAD_TIMEOUT_MS)).data}else console.error('Failed to claim onboarding slot:',claimError.message)}return data as Profile|null}catch(error){console.error('Profile load failed:',error);return null}};
 const refreshProfile=async()=>{const uid=user?.id;if(!uid)return;const generation=++profileGenerationRef.current;const nextProfile=await fetchProfile(uid,user??undefined);if(generation===profileGenerationRef.current&&activeUserIdRef.current===uid)setProfile(nextProfile)};
 useEffect(()=>{let mounted=true;const loadInitialSession=async()=>{let generation=profileGenerationRef.current;try{const {data:{session}}=await withTimeout(supabase.auth.getSession(),SIGN_IN_TIMEOUT_MS);if(!mounted)return;setSession(session);setUser(session?.user??null);const uid=session?.user.id??null;activeUserIdRef.current=uid;generation=++profileGenerationRef.current;if(uid){const nextProfile=await fetchProfile(uid,session!.user);if(mounted&&generation===profileGenerationRef.current&&activeUserIdRef.current===uid)setProfile(nextProfile)}else if(mounted&&generation===profileGenerationRef.current)setProfile(null)}catch(error){console.error('Initial auth session load failed:',error)}finally{if(mounted&&generation===profileGenerationRef.current){bootstrapReadyRef.current=true;setLoading(false)}}};void loadInitialSession();const {data:{subscription}}=supabase.auth.onAuthStateChange((event,s)=>{if(!mounted)return;setSession(s);setUser(s?.user??null);const nextUserId=s?.user.id??null;if(event==='SIGNED_OUT'||!nextUserId){activeUserIdRef.current=null;profileGenerationRef.current+=1;setProfile(null);setLoading(false);return}if(signingInRef.current)return;if(!bootstrapReadyRef.current&&event==='INITIAL_SESSION')return;if(activeUserIdRef.current===nextUserId)return;activeUserIdRef.current=nextUserId;const generation=++profileGenerationRef.current;setProfile(null);setLoading(true);void Promise.resolve().then(async()=>{const nextProfile=await fetchProfile(nextUserId,s!.user);if(!mounted||generation!==profileGenerationRef.current||activeUserIdRef.current!==nextUserId)return;setProfile(nextProfile);setLoading(false)})});return()=>{mounted=false;profileGenerationRef.current+=1;subscription.unsubscribe()}},[]);
 const signIn=async(email:string,password:string)=>{signingInRef.current=true;let signInGeneration:number|null=null;try{const {data,error}=await withTimeout(supabase.auth.signInWithPassword({email,password}),SIGN_IN_TIMEOUT_MS);if(error)return{error:error.message};if(!data.session?.user)return{error:'تعذر إنشاء جلسة تسجيل الدخول.'};setSession(data.session);setUser(data.session.user);activeUserIdRef.current=data.session.user.id;const generation=++profileGenerationRef.current;signInGeneration=generation;setProfile(null);setLoading(true);const nextProfile=await fetchProfile(data.session.user.id,data.session.user);if(generation!==profileGenerationRef.current||activeUserIdRef.current!==data.session.user.id)return{error:'تغيرت جلسة المستخدم أثناء تحميل الملف الشخصي. أعد المحاولة.'};if(!nextProfile)return{error:'تم تسجيل الدخول لكن تعذر تحميل ملف المستخدم. تحقق من صلاحيات الحساب ثم أعد المحاولة.'};setProfile(nextProfile);return{error:null}}catch(error){console.error('Sign-in failed:',error);return{error:'تعذر إكمال تسجيل الدخول. يرجى المحاولة مرة أخرى.'}}finally{signingInRef.current=false;if(signInGeneration===null||signInGeneration===profileGenerationRef.current)setLoading(false)}};
 const requestPasswordReset=async(email:string)=>{try{const redirectTo=typeof window!=='undefined'?`${window.location.origin}/`:'/';const {error}=await withTimeout(supabase.auth.resetPasswordForEmail(email,{redirectTo}),PASSWORD_RESET_TIMEOUT_MS);return{error:error?.message??null}}catch(error){console.error('Password reset request failed:',error);return{error:'تعذر إرسال رابط استعادة كلمة المرور. يرجى المحاولة مرة أخرى.'}}};
 const updatePassword=async(password:string)=>{try{const {error}=await withTimeout(supabase.auth.updateUser({password}),PASSWORD_RESET_TIMEOUT_MS);return{error:error?.message??null}}catch(error){console.error('Password update failed:',error);return{error:'تعذر تحديث كلمة المرور. يرجى المحاولة مرة أخرى.'}}};
 const signOut=async()=>{await supabase.auth.signOut();setPermissions([]);setPermissionsLoaded(false);setPermissionScope(null);profileGenerationRef.current+=1;activeUserIdRef.current=null;setSession(null);setUser(null);setProfile(null);setLoading(false)};
 return <AuthContext.Provider value={{session,user,profile,loading,permissions:scope && scope===permissionScope ? permissions : [],permissionsLoaded:scope !== null && scope===permissionScope && permissionsLoaded,hasPermission,signIn,requestPasswordReset,updatePassword,signOut,refreshProfile}}>{children}</AuthContext.Provider>
}
export function useAuth(){const ctx=useContext(AuthContext);if(!ctx)throw new Error('useAuth must be used within AuthProvider');return ctx}
