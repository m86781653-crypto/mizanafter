import { useEffect, useState } from 'react';
import { supabase } from '@/lib/supabase';

type PendingFactor = { id:string; svg:string };

export function AccountMfa({challengeOnly=false}: {challengeOnly?:boolean}) {
  const [factor,setFactor] = useState<string>();
  const [pending,setPending] = useState<PendingFactor>();
  const [code,setCode] = useState('');
  const [busy,setBusy] = useState(true);
  const [error,setError] = useState('');
  useEffect(()=>{
    let active = true;
    void supabase.auth.mfa.listFactors().then(result=>{
      if (!active) return;
      setFactor(result.data?.totp[0]?.id);
      if (result.error) setError('تعذر التحقق من وسائل المصادقة الإضافية.');
      setBusy(false);
    });
    return ()=>{active=false;};
  },[]);
  async function enroll() {
    setError('');
    setBusy(true);
    try {
      const result = await supabase.auth.mfa.enroll({factorType:'totp'});
      if (result.error) throw result.error;
      setPending({id:result.data.id,svg:result.data.totp.qr_code});
    } catch { setError('تعذر إعداد تطبيق المصادقة.'); }
    finally { setBusy(false); }
  }
  async function verify(event:React.FormEvent) {
    event.preventDefault();
    const factorId = pending?.id ?? factor;
    if (!factorId || !/^\d{6}$/.test(code)) return;
    setBusy(true);
    setError('');
    try {
      const {error:verificationError} = await supabase.auth.mfa.challengeAndVerify({factorId,code});
      if (verificationError) throw verificationError;
      setFactor(factorId);
      setCode('');
      setPending(undefined);
    } catch { setError('تعذر التحقق من الرمز. جرّب رمزاً جديداً من تطبيق المصادقة.'); }
    finally { setBusy(false); }
  }

  return <section className="card space-y-3 p-5" dir="rtl">
    <h2 className="font-bold">المصادقة الثنائية</h2>
    {error && <p role="alert" className="text-error-700">{error}</p>}
    {factor && !challengeOnly && <p>تطبيق المصادقة مفعّل.</p>}
    {challengeOnly && <p>أدخل رمز تطبيق المصادقة للمتابعة.</p>}
    {pending && <img className="h-40 w-40" src={pending.svg} alt="امسح رمز إعداد تطبيق المصادقة"/>}
    {(pending || (challengeOnly && factor)) && <form onSubmit={verify} className="space-y-2">
      <label>رمز التحقق<input className="input-field" type="text" dir="ltr" value={code}
        inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}" maxLength={6}
        onChange={event=>setCode(event.target.value)} required/></label>
      <button className="btn-primary" disabled={busy}>تحقق</button>
    </form>}
    {!factor && !pending && !challengeOnly && !error && <button className="btn-secondary" disabled={busy} onClick={()=>void enroll()}>إعداد تطبيق المصادقة</button>}
  </section>;
}
