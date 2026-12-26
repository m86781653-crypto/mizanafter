import { AccountMfa } from '@/components/AccountMfa';
import { supabase } from '@/lib/supabase';
import { lazy, Suspense, useEffect, useState } from 'react';
import { AuthProvider, useAuth } from '@/context/AuthContext';
import { ProjectProvider } from '@/context/ProjectContext';
import { Layout } from '@/components/Layout';
import { LoginPage } from '@/pages/LoginPage';
import { OnboardingPage } from '@/pages/OnboardingPage';
import { ResetPasswordPage } from '@/pages/ResetPasswordPage';
import { ChangePasswordPage } from '@/pages/ChangePasswordPage';
// Keep field capture, OCR and sync available without fetching a route chunk.
import { ReadingsPage } from '@/pages/ReadingsPage';
import { isOperationsDashboard, roleAccess, type PageId } from '@/lib/page-access';


function chunkUnavailable() {
  return { default: () => <div role="alert" className="card p-4">
    تعذر تحميل الصفحة. تحقق من الاتصال ثم أعد تحميل التطبيق.
    <button type="button" className="btn-secondary" onClick={() => window.location.reload()}>إعادة التحميل</button>
  </div> };
}

const DashboardPage = lazy(() => import('@/pages/DashboardPage').then(m => ({ default: m.DashboardPage })).catch(chunkUnavailable));
const OperationsDashboard = lazy(() => import('@/pages/OperationsDashboard').then(m => ({ default: m.OperationsDashboard })).catch(chunkUnavailable));
const InfrastructurePage = lazy(() => import('@/pages/InfrastructurePage').then(m => ({ default: m.InfrastructurePage })).catch(chunkUnavailable));
const CustomersPage = lazy(() => import('@/pages/CustomersPage').then(m => ({ default: m.CustomersPage })).catch(chunkUnavailable));
const BillingPage = lazy(() => import('@/pages/BillingPage').then(m => ({ default: m.BillingPage })).catch(chunkUnavailable));
const MaintenancePage = lazy(() => import('@/pages/MaintenancePage').then(m => ({ default: m.MaintenancePage })).catch(chunkUnavailable));
const SettingsPage = lazy(() => import('@/pages/SettingsPage').then(m => ({ default: m.SettingsPage })).catch(chunkUnavailable));
const ProjectsPage = lazy(() => import('@/pages/ProjectsPage').then(m => ({ default: m.ProjectsPage })).catch(chunkUnavailable));
const SupervisoryReportsPage = lazy(() => import('@/pages/SupervisoryReportsPage').then(m => ({ default: m.SupervisoryReportsPage })).catch(chunkUnavailable));
const ReportsPage = lazy(() => import('@/pages/ReportsPage').then(m => ({ default: m.ReportsPage })).catch(chunkUnavailable));
const CopilotPage = lazy(() => import('@/pages/CopilotPage').then(m => ({ default: m.CopilotPage })).catch(chunkUnavailable));
const UsersPage = lazy(() => import('@/pages/UsersPage').then(m => ({ default: m.UsersPage })).catch(chunkUnavailable));
const LossAnalysisPage = lazy(() => import('@/pages/LossAnalysisPage').then(m => ({ default: m.LossAnalysisPage })).catch(chunkUnavailable));
const CostsPage = lazy(() => import('@/pages/CostsPage').then(m => ({ default: m.CostsPage })).catch(chunkUnavailable));

function AuthedApp(){
  const {profile,loading,session,signOut}=useAuth();
  const token = session?.access_token;
  const hasVerifiedFactor = session?.user.factors?.some(factor => factor.status === 'verified') ?? false;
  const [mfa,setMfa] = useState<{token:string;needed:boolean}>();
  useEffect(() => {
    if (!token || !hasVerifiedFactor) return;
    let active = true;
    void supabase.auth.mfa.getAuthenticatorAssuranceLevel().then(({data}) => {
      if (active) setMfa({token, needed: data?.nextLevel === 'aal2' && data.currentLevel !== 'aal2'});
    }).catch(() => {
      if (active) setMfa({token, needed:true});
    });
    return () => { active = false; };
  }, [token,hasVerifiedFactor]);
  const [pageSelection,setPageSelection]=useState<{userId:string;page:PageId}|null>(null);
  const isOnboardingRoute = typeof window !== 'undefined' && window.location.pathname === '/onboarding';

  useEffect(() => {
    if (isOnboardingRoute && !loading && profile) {
      window.location.replace('/');
    }
  }, [isOnboardingRoute, loading, profile]);

  if (isOnboardingRoute) {
    if (loading) return <div className="min-h-screen flex items-center justify-center bg-neutral-50"><p>جاري التحميل...</p></div>;
    if (profile) return null;
    return <OnboardingPage />;
  }
  const isRecoveryFlow=typeof window!=='undefined' && window.location.hash.includes('type=recovery');

  if(isRecoveryFlow)return <ResetPasswordPage/>;
  if(loading)return <div className="min-h-screen flex items-center justify-center bg-neutral-50"><p>جاري التحميل...</p></div>;
  if(!profile)return <LoginPage/>;
  if(hasVerifiedFactor && token && mfa?.token !== token) return <div className="p-6" role="status">جاري التحقق من أمان الحساب…</div>;
  if(hasVerifiedFactor && mfa?.needed) return <div className="mx-auto max-w-md space-y-3 p-5"><AccountMfa challengeOnly/>
    <button className="btn-secondary" onClick={()=>void signOut()}>تسجيل الخروج</button></div>;
  if(profile.must_change_password)return <div className="min-h-screen bg-neutral-50 flex items-center justify-center p-4"><ChangePasswordPage/></div>;

  const allowedPages=roleAccess[profile.role]||['dashboard'];
  const roleDefaultPage: PageId = (profile.role === 'platform_admin' || profile.role === 'central_governance') ? 'projects' : profile.role === 'meter_reader' ? 'readings' : profile.role === 'collection_officer' ? 'billing' : profile.role === 'operations_maintenance' ? 'infrastructure' : 'dashboard';
  const effectivePage=pageSelection?.userId===profile.id && allowedPages.includes(pageSelection.page) ? pageSelection.page : roleDefaultPage;

  const renderPage=()=>{
    switch(effectivePage){
      case'dashboard':return isOperationsDashboard(profile.role) ? <OperationsDashboard/> : <DashboardPage/>;
      case'projects':return <ProjectsPage onOpenProject={() => handleNavigate('dashboard')}/>;
      case'infrastructure':return <InfrastructurePage/>;
      case'customers':return <CustomersPage/>;
      case'readings':return <ReadingsPage/>;
      case'billing':return <BillingPage/>;
      case'maintenance':return <MaintenancePage/>;
      case'reports':return profile.role === 'central_governance' ? <SupervisoryReportsPage/> : <ReportsPage/>;
      case'loss-analysis':return <LossAnalysisPage/>;
      case'costs':return <CostsPage/>;
      case'users':return <UsersPage/>;
      case'copilot':return <CopilotPage/>;
      case'settings':return <SettingsPage/>;
      default:return <DashboardPage/>;
    }
  };

  const handleNavigate=(p:string)=>{if(allowedPages.includes(p as PageId))setPageSelection({userId:profile.id,page:p as PageId});};

  return <ProjectProvider><Layout activePage={effectivePage} onNavigate={handleNavigate} allowedPages={allowedPages}>
    <Suspense fallback={<p role="status">جارٍ تحميل الصفحة…</p>}>{renderPage()}</Suspense>
  </Layout></ProjectProvider>;
}

function App() {
  // A cold start has no server-validated authorization in this runtime.
  const [startedOffline] = useState(() => !navigator.onLine);
  if (startedOffline) {
    return (
      <main className="min-h-screen flex items-center justify-center bg-neutral-50 p-4">
        <section className="card max-w-md p-6 space-y-4">
          <h1 className="text-lg font-bold">يلزم الاتصال للتحقق من الوصول</h1>
          <p>اتصل بالإنترنت ثم أعد التحقق. تبقى القراءات والصور المحفوظة على الجهاز.</p>
          <button type="button" className="btn-primary" onClick={() => window.location.reload()}>
            إعادة التحقق
          </button>
        </section>
      </main>
    );
  }
  return <AuthProvider><AuthedApp/></AuthProvider>;
}
export default App;
