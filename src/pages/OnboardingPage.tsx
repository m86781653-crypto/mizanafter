import { useState } from 'react';
import { supabase } from '@/lib/supabase';
import { useAuth } from '@/context/AuthContext';
import { AlertCircle, CheckCircle2, KeyRound, Scale } from 'lucide-react';

export function OnboardingPage() {
  const { user, refreshProfile } = useAuth();
  const [token, setToken] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [confirm, setConfirm] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setNotice(null);
    const invitation = token.trim();
    if (user) {
      if (!invitation) {
        setError('أدخل رمز التهيئة.');
        return;
      }
      setLoading(true);
      try {
        const { error: claimError } = await supabase.rpc('mizan_claim_subtenant_user_slot', {
          p_onboarding_token: invitation,
        });
        if (claimError) throw claimError;
        setToken('');
        await refreshProfile();
      } catch {
        setError('تعذر إتمام التهيئة. تحقق من الرمز أو تواصل مع المسؤول.');
      } finally {
        setLoading(false);
      }
      return;
    }
    const normalizedEmail = email.trim().toLowerCase();
    if (!invitation || !normalizedEmail || !password) {
      setError('أدخل البريد الإلكتروني ورمز التهيئة وكلمة المرور.');
      return;
    }
    if (password.length < 8) {
      setError('يجب أن تتكون كلمة المرور من 8 أحرف على الأقل.');
      return;
    }
    if (password !== confirm) {
      setError('تأكيد كلمة المرور غير مطابق.');
      return;
    }

    setLoading(true);
    try {
      await supabase.auth.signUp({
        email: normalizedEmail,
        password,
        options: {
          data: { onboarding_token: invitation },
          emailRedirectTo: window.location.origin + '/',
        },
      });
    } catch {
      // Keep the public response independent of account and invitation state.
    } finally {
      setNotice('إذا أمكن تفعيل الحساب، اتبع تعليمات البريد الإلكتروني أو سجّل الدخول.');
      setLoading(false);
    }
  };

  return (
    <div className="min-h-screen flex items-center justify-center bg-gradient-to-br from-primary-900 via-primary-800 to-primary-950 p-4" dir="rtl">
      <div className="w-full max-w-md bg-white rounded-2xl shadow-2xl p-8">
        <div className="flex flex-col items-center mb-7">
          <div className="p-3 rounded-2xl bg-gradient-to-br from-primary-600 to-primary-800 text-white shadow-lg mb-4"><Scale size={34} /></div>
          <h1 className="text-2xl font-bold text-neutral-900">تهيئة حساب ميزان AI</h1>
          <p className="text-sm text-neutral-500 mt-1 text-center">{user ? 'استخدم رمز الدعوة لربط حسابك بالمشروع.' : 'استخدم رمز الدعوة لتفعيل حسابك.'}</p>
        </div>
        <form onSubmit={submit} className="space-y-4">
          {!user && <div><label htmlFor="onboarding-email" className="label-field">البريد الإلكتروني</label><input id="onboarding-email" autoComplete="username" type="email" required value={email} onChange={(e) => setEmail(e.target.value)} className="input-field" dir="ltr" /></div>}
          <div><label htmlFor="onboarding-token" className="label-field">رمز التهيئة</label><input id="onboarding-token" required value={token} onChange={(e) => setToken(e.target.value)} className="input-field font-mono" dir="ltr" autoComplete="one-time-code" /></div>
          {!user && <>
          <div><label htmlFor="onboarding-password" className="label-field">كلمة المرور الجديدة</label><input id="onboarding-password" autoComplete="new-password" type="password" required value={password} onChange={(e) => setPassword(e.target.value)} className="input-field" dir="ltr" /></div>
          <div><label htmlFor="onboarding-confirm" className="label-field">تأكيد كلمة المرور</label><input id="onboarding-confirm" autoComplete="new-password" type="password" required value={confirm} onChange={(e) => setConfirm(e.target.value)} className="input-field" dir="ltr" /></div>
          </>}
          {error && <div role="alert" className="flex items-start gap-2 rounded-xl bg-error-50 text-error-700 px-4 py-3 text-sm"><AlertCircle size={18} className="mt-0.5 shrink-0" /><span>{error}</span></div>}
          {notice && <div role="status" className="flex items-start gap-2 rounded-xl bg-success-50 text-success-700 px-4 py-3 text-sm"><CheckCircle2 size={18} className="mt-0.5 shrink-0" /><span>{notice}</span></div>}
          <button type="submit" disabled={loading} className="btn-primary w-full flex items-center justify-center gap-2"><KeyRound size={18} />{loading ? 'جارٍ التحقق...' : user ? 'ربط الحساب' : 'إنشاء الحساب'}</button>
        </form>
        <button onClick={() => { window.location.href = '/'; }} className="w-full mt-3 text-sm text-primary-700 hover:text-primary-900">العودة لتسجيل الدخول</button>
      </div>
    </div>
  );
}
