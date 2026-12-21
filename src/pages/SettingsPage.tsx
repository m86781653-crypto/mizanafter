import { toArabicError } from '@/lib/arabic-error';
import { AccountMfa } from '@/components/AccountMfa';
import { useEffect, useState } from 'react';
import { supabase } from '@/lib/supabase';
import { useProject } from '@/context/ProjectContext';
import { useAuth, roleLabels } from '@/context/AuthContext';
import { displayLabel, formatRelativeTime } from '@/lib/utils';
import { Settings, Bell, History, Cpu, CheckCircle, AlertCircle, KeyRound, Lock, Eye, EyeOff, User } from 'lucide-react';
import type { AuditLog, AiLog, Notification, UserRole } from '@/types';

type Tab = 'general' | 'security' | 'audit' | 'ai_logs' | 'notifications';

const auditTables = {
  projects: 'المشاريع', tenants: 'الجهات', profiles: 'حسابات المستخدمين',
  subtenant_user_slots: 'دعوات المستخدمين', customers: 'المشتركون', meters: 'العدادات',
  meter_readings: 'قراءات العدادات', invoice: 'الفواتير', invoices: 'الفواتير',
  payments: 'الدفعات', tariffs: 'التعرفة', asset: 'الأصول', assets: 'الأصول',
  fault: 'الأعطال', faults: 'الأعطال', maintenance_work_order: 'أوامر الصيانة',
  maintenance_work_orders: 'أوامر الصيانة', service_interruption: 'انقطاعات الخدمة',
  service_interruptions: 'انقطاعات الخدمة', mizan_project_period_closures: 'إقفالات الفترات',
};
const auditActions = {
  create: 'إنشاء', insert: 'إضافة', update: 'تعديل', delete: 'حذف',
  row_insert: 'إضافة', row_update: 'تعديل', row_delete: 'حذف',
  mrx_capture: 'تسجيل قراءة', mrx_quality_review: 'مراجعة قراءة',
  payment_recorded: 'تسجيل دفعة', payment_approved: 'اعتماد دفعة', payment_rejected: 'رفض دفعة',
  invoice_created: 'إصدار فاتورة', invoice_created_automatically: 'إصدار فاتورة آلياً',
  asset_registered: 'تسجيل أصل', fault_reported: 'تسجيل عطل',
  work_order_created: 'إنشاء أمر صيانة', work_order_assigned: 'إسناد أمر صيانة',
  work_order_status_changed: 'تغيير حالة أمر صيانة', work_order_executed: 'تنفيذ أمر صيانة',
  work_order_closed: 'إغلاق أمر صيانة', maintenance_memo_issued: 'إصدار مذكرة صيانة',
  project_period_closed: 'إقفال فترة', service_interruption_restored: 'استعادة الخدمة',
};
const aiOperations = { mizan_copilot: 'سؤال مساعد ميزان' };

function auditColor(action: string) {
  switch (action.toLowerCase()) {
    case 'insert': case 'row_insert': case 'create': return 'bg-success-100 text-success-700';
    case 'update': case 'row_update': return 'bg-warning-100 text-warning-700';
    case 'delete': case 'row_delete': return 'bg-error-100 text-error-700';
    default: return 'bg-neutral-100 text-neutral-700';
  }
}

export function SettingsPage() {
  const { currentProject } = useProject();
  const { profile, user } = useAuth();
  const [selectedTab, setTab] = useState<Tab>('general');
  const isCentral = profile?.role === 'central_governance';
  const tab = isCentral || selectedTab === 'security' ? selectedTab : 'general';
  const [activityError,setActivityError] = useState<string | null>(null);
  const [auditLogs, setAuditLogs] = useState<AuditLog[]>([]);
  const [aiLogs, setAiLogs] = useState<AiLog[]>([]);
  const [notifications, setNotifications] = useState<Notification[]>([]);

  // Password change state
  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [showPasswords, setShowPasswords] = useState(false);
  const [pwdError, setPwdError] = useState<string | null>(null);
  const [pwdSuccess, setPwdSuccess] = useState(false);
  const [pwdLoading, setPwdLoading] = useState(false);

  useEffect(() => {
    if (!isCentral) return;
    let active = true;
    setActivityError(null);
    setAuditLogs([]);
    setAiLogs([]);
    setNotifications([]);
    void supabase.rpc('mizan_central_admin_activity',{p_project_id:currentProject?.id ?? null}).then(({data,error}) => {
      if (!active) return;
      setActivityError(error ? toArabicError(error) : null);
      setAuditLogs(data?.audit ?? []);
      setAiLogs(data?.ai_logs ?? []);
      setNotifications(data?.notifications ?? []);
    });
    return () => { active = false; };
  }, [currentProject, isCentral]);

  const handleChangePassword = async (e: React.FormEvent) => {
    e.preventDefault();
    setPwdError(null);
    if (newPassword.length < 8) { setPwdError('كلمة المرور الجديدة يجب أن تكون 8 أحرف على الأقل'); return; }
    if (!/[A-Z]/.test(newPassword) || !/[a-z]/.test(newPassword) || !/[0-9]/.test(newPassword)) {
      setPwdError('كلمة المرور يجب أن تحتوي على حروف كبيرة وصغيرة وأرقام'); return;
    }
    if (newPassword !== confirmPassword) { setPwdError('كلمتا المرور غير متطابقتين'); return; }

    setPwdLoading(true);
    try {
      const { error: updateError } = await supabase.auth.updateUser({ password: newPassword });
      if (updateError) {
        setPwdError(toArabicError(updateError));
        return;
      }

      const { error: profileError } = await supabase.rpc('mizan_complete_password_change');
      if (profileError) {
        setPwdError('تم تغيير كلمة المرور، لكن تعذر إكمال إعداد الحساب. أعد تحميل الصفحة ثم حاول مرة أخرى.');
        return;
      }

      setPwdSuccess(true);
      setCurrentPassword(''); setNewPassword(''); setConfirmPassword('');
    } catch (error) {
      setPwdError(toArabicError(error));
    } finally {
      setPwdLoading(false);
    }
  };

  const tabs = [
    { id: 'general' as Tab, label: 'معلومات الحساب', icon: Settings },
    { id: 'security' as Tab, label: 'الأمان وكلمة المرور', icon: Lock },
    { id: 'audit' as Tab, label: 'سجل التدقيق', icon: History },
    { id: 'ai_logs' as Tab, label: 'سجل الذكاء الاصطناعي', icon: Cpu },
    { id: 'notifications' as Tab, label: 'الإشعارات الإدارية', icon: Bell },
  ];

  return (
    <div className="space-y-6 animate-fade-in">
      <div>
        <h1 className="text-2xl font-bold text-neutral-900">{isCentral ? 'الإعدادات والإدارة' : 'إعدادات الحساب'}</h1>

      </div>

      <div className="flex gap-1 bg-neutral-100 p-1 rounded-xl w-fit overflow-x-auto">
        {(isCentral ? tabs : tabs.slice(0, 2)).map((t) => {
          const Icon = t.icon;
          return (
            <button key={t.id} onClick={() => setTab(t.id)} className={`flex items-center gap-2 px-4 py-2.5 rounded-lg text-sm font-medium transition-all whitespace-nowrap ${tab === t.id ? 'bg-white text-primary-700 shadow-sm' : 'text-neutral-600'}`}>
              <Icon size={16} /> {t.label}
            </button>
          );
        })}
      </div>

      {tab === 'general' && (
        <div className="max-w-md">
          {/* User Profile Card */}
          <div className="card p-5">
            <div className="flex items-center gap-2 mb-4"><User size={20} className="text-primary-600" /><h3 className="font-bold text-neutral-800">معلومات الحساب</h3></div>
            <div className="space-y-2 text-sm">
              <div className="flex justify-between"><span className="text-neutral-400">الاسم</span><span className="font-medium text-neutral-700">{profile?.full_name || '—'}</span></div>
              <div className="flex justify-between items-center"><span className="text-neutral-400">الدور</span><span className="px-2 py-0.5 rounded-md bg-primary-50 text-primary-700 text-xs font-medium">{profile ? roleLabels[profile.role as UserRole] : '—'}</span></div>
              <div className="flex justify-between"><span className="text-neutral-400">المشروع الحالي</span><span className="font-medium text-neutral-700">{currentProject?.name_ar || '—'}</span></div>
              {profile?.phone && <div className="flex justify-between"><span className="text-neutral-400">الهاتف</span><span className="font-medium text-neutral-700" dir="ltr" style={{ textAlign: 'right' }}>{profile.phone}</span></div>}
            </div>
          </div>
        </div>
      )}

      {tab === 'security' && (
        <div className="max-w-md">
          {pwdSuccess ? (
            <div className="card p-6 text-center">
              <div className="w-14 h-14 rounded-full bg-success-100 text-success-600 flex items-center justify-center mx-auto mb-3"><CheckCircle size={32} /></div>
              <h3 className="font-bold text-neutral-900 mb-1">تم تغيير كلمة المرور بنجاح</h3>
              <p className="text-sm text-neutral-500 mb-4">استخدم كلمة المرور الجديدة في تسجيل الدخول القادم</p>
              <button onClick={() => setPwdSuccess(false)} className="btn-secondary">إغلاق</button>
            </div>
          ) : (
            <div className="card p-6">
              <div className="flex items-center gap-2 mb-4"><KeyRound size={20} className="text-primary-600" /><h3 className="font-bold text-neutral-800">تغيير كلمة المرور</h3></div>
              <form onSubmit={handleChangePassword} className="space-y-4">
                <div>
                  <label htmlFor="settings-current-password" className="label-field">كلمة المرور الحالية</label>
                  <div className="relative">
                    <input id="settings-current-password" autoComplete="current-password" type={showPasswords ? 'text' : 'password'} value={currentPassword} onChange={(e) => setCurrentPassword(e.target.value)} required className="input-field pl-10" dir="ltr" style={{ textAlign: 'right' }} />
                    <button type="button" aria-label={showPasswords ? 'إخفاء كلمات المرور' : 'إظهار كلمات المرور'}
                      onClick={() => setShowPasswords(!showPasswords)} className="absolute left-1 top-1/2 -translate-y-1/2 rounded p-2 text-neutral-600">{showPasswords ? <EyeOff size={18} /> : <Eye size={18} />}</button>
                  </div>
                </div>
                <div>
                  <label htmlFor="settings-new-password" className="label-field">كلمة المرور الجديدة</label>
                  <input id="settings-new-password" autoComplete="new-password" type={showPasswords ? 'text' : 'password'} value={newPassword} onChange={(e) => setNewPassword(e.target.value)} required className="input-field" dir="ltr" style={{ textAlign: 'right' }} />
                </div>
                <div>
                  <label htmlFor="settings-confirm-password" className="label-field">تأكيد كلمة المرور</label>
                  <input id="settings-confirm-password" autoComplete="new-password" type={showPasswords ? 'text' : 'password'} value={confirmPassword} onChange={(e) => setConfirmPassword(e.target.value)} required className="input-field" dir="ltr" style={{ textAlign: 'right' }} />
                </div>
                {pwdError && <div role="alert" className="flex items-center gap-2 px-3 py-2 rounded-lg bg-error-50 text-error-700 text-sm"><AlertCircle size={16} /><span>{pwdError}</span></div>}
                <div className="text-xs text-neutral-600 space-y-0.5">
                  <p className="text-neutral-500">المتطلبات:</p>
                  <ul className="list-disc ps-4">
                    <li>8 أحرف على الأقل</li>
                    <li>حروف كبيرة وصغيرة وأرقام</li>
                  </ul>
                </div>
                <button type="submit" disabled={pwdLoading} className="btn-primary w-full">
                  <Lock size={18} /> {pwdLoading ? 'جاري التغيير...' : 'تغيير كلمة المرور'}
                </button>
              </form>
            </div>
          )}
        </div>
      )}

      {tab === 'security' && <AccountMfa key={user?.id}/> }

      {activityError && (tab === 'audit' || tab === 'ai_logs' || tab === 'notifications') &&
        <p role="alert">{activityError}</p>}
      {tab === 'audit' && (
        <div className="card overflow-x-auto">
          {auditLogs.length === 0 ? (
            <p className="text-center text-sm text-neutral-400 py-12">لا توجد سجلات تدقيق</p>
          ) : (
            <table className="w-full text-sm">
              <thead>
                <tr className="text-right text-xs text-neutral-400 border-b border-neutral-200 bg-neutral-50">
                  <th className="px-4 py-3 font-medium">العملية</th>
                  <th className="px-4 py-3 font-medium">الجدول</th>
                  <th className="px-4 py-3 font-medium">الوقت</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-neutral-100">
                {auditLogs.map((log) => (
                  <tr key={log.id} className="hover:bg-neutral-50 transition-smooth">
                    <td className="px-4 py-3"><span className={`badge ${auditColor(log.action)}`}>{displayLabel(auditActions, log.action.toLowerCase())}</span></td>
                    <td className="px-4 py-3 font-medium text-neutral-700">{displayLabel(auditTables, log.table_name)}</td>
                    <td className="px-4 py-3 text-xs text-neutral-400">{formatRelativeTime(log.created_at)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      )}

      {tab === 'ai_logs' && (
        <div className="card overflow-x-auto">
          {aiLogs.length === 0 ? (
            <p className="text-center text-sm text-neutral-400 py-12">لا توجد سجلات ذكاء اصطناعي</p>
          ) : (
            <table className="w-full text-sm">
              <thead>
                <tr className="text-right text-xs text-neutral-400 border-b border-neutral-200 bg-neutral-50">
                  <th className="px-4 py-3 font-medium">العملية</th>
                  <th className="px-4 py-3 font-medium">الثقة</th>
                  <th className="px-4 py-3 font-medium">المدة (مللي ثانية)</th>
                  <th className="px-4 py-3 font-medium">الحالة</th>
                  <th className="px-4 py-3 font-medium">الوقت</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-neutral-100">
                {aiLogs.map((log) => (
                  <tr key={log.id} className="hover:bg-neutral-50 transition-smooth">
                    <td className="px-4 py-3 font-medium text-neutral-700">{displayLabel(aiOperations, log.operation)}</td>
                    <td className="px-4 py-3 text-neutral-600">{log.confidence != null ? `${log.confidence}%` : '—'}</td>
                    <td className="px-4 py-3 text-neutral-600">{log.duration_ms ?? '—'}</td>
                    <td className="px-4 py-3">{log.success ? <CheckCircle size={16} className="text-success-600" /> : <AlertCircle size={16} className="text-error-600" />}</td>
                    <td className="px-4 py-3 text-xs text-neutral-400">{formatRelativeTime(log.created_at)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      )}

      {tab === 'notifications' && (
        <div className="space-y-3">
          {notifications.length === 0 ? (
            <div className="card"><p className="text-center text-sm text-neutral-400 py-12">لا توجد إشعارات</p></div>
          ) : (
            notifications.map((n) => (
              <div key={n.id} className="card p-4">
                <div className="flex items-start justify-between gap-3">
                  <div className="flex items-start gap-3 flex-1">
                    <div className={`p-2 rounded-lg shrink-0 ${n.severity === 'high' ? 'bg-error-50 text-error-600' : n.severity === 'warning' ? 'bg-warning-50 text-warning-600' : 'bg-primary-50 text-primary-600'}`}>
                      <Bell size={18} />
                    </div>
                    <div className="flex-1">
                      <p className="font-semibold text-neutral-800 text-sm">{n.title_ar}</p>
                      {n.body_ar && <p className="text-sm text-neutral-500 mt-0.5">{n.body_ar}</p>}
                      <p className="text-xs text-neutral-400 mt-1">{formatRelativeTime(n.created_at)}</p>
                    </div>
                  </div>
                </div>
              </div>
            ))
          )}
        </div>
      )}

    </div>
  );
}
