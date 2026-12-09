import { isOperationsDashboard } from '@/lib/page-access';
import { useState,type ReactNode,useEffect } from 'react';
import { LayoutDashboard,Building2,Droplets,Users,Gauge,Receipt,Wrench,BarChart3,Bot,Settings,Menu,X,Bell,ChevronDown,Scale,LogOut,ChartNoAxesCombined,WalletCards,UserCog } from 'lucide-react';
import { useProject } from '@/context/ProjectContext'; import { useAuth,roleLabels } from '@/context/AuthContext'; import { formatRelativeTime } from '@/lib/utils'; import type { Notification,UserRole } from '@/types'; import { supabase } from '@/lib/supabase';
interface LayoutProps{activePage:string;onNavigate:(page:string)=>void;allowedPages:string[];children:ReactNode}
const navConfig:any[]=[
{id:'dashboard',label:'لوحة القيادة',icon:LayoutDashboard},{id:'projects',label:'المشاريع',icon:Building2},{id:'infrastructure',label:'البنية التحتية',icon:Droplets},{id:'customers',label:'المشتركين والعدادات',icon:Users},{id:'readings',label:'قراءة العدادات',icon:Gauge},{id:'billing',label:'الفوترة والتحصيل',icon:Receipt},{id:'maintenance',label:'التشغيل والصيانة',icon:Wrench},{id:'reports',label:'التقارير والتحليلات',icon:BarChart3},{id:'loss-analysis',label:'تحليل الفاقد وميزان المياه',icon:ChartNoAxesCombined},{id:'costs',label:'التكلفة والاستدامة',icon:WalletCards},{id:'users',label:'مستخدمو المشروع',icon:UserCog},{id:'copilot',label:'مساعد ميزان',icon:Bot},{id:'settings',label:'الإعدادات',icon:Settings}];
export function Layout({activePage,onNavigate,allowedPages,children}:LayoutProps){const{currentProject,projects,setCurrentProjectId,loading,isCentralTenant}=useProject();const{profile,signOut}=useAuth();const[sidebarOpen,setSidebarOpen]=useState(false);const[projectMenuOpen,setProjectMenuOpen]=useState(false);const[notifOpen,setNotifOpen]=useState(false);const[userMenuOpen,setUserMenuOpen]=useState(false);const[notifications,setNotifications]=useState<Notification[]>([]);const central=isCentralTenant;const visibleNav=navConfig.filter(i=>allowedPages.includes(i.id) && !(i.id === 'settings' && isOperationsDashboard(profile?.role)));const [notificationStatus, setNotificationStatus] = useState<'loading' | 'ready' | 'error'>('ready');
const notificationProjectId = currentProject?.id;
useEffect(() => {
  setNotifications([]);
  setNotifOpen(false);
  setNotificationStatus('ready');
}, [notificationProjectId]);
useEffect(() => {
  if (!notifOpen || !notificationProjectId || central) return;
  let active = true;
  setNotificationStatus('loading');
  void (async () => {
    const { data, error } = await supabase.from('notifications').select('*')
      .eq('project_id', notificationProjectId).order('created_at', { ascending: false }).limit(10);
    if (!active) return;
    setNotifications((data || []) as Notification[]);
    setNotificationStatus(error ? 'error' : 'ready');
  })();
  return () => { active = false; };
}, [notifOpen, notificationProjectId, central]);
const unreadCount=notifications.filter(n=>!n.is_read).length;const handleNavigate=(p:string)=>{onNavigate(p);setSidebarOpen(false)};const userInitial=profile?.full_name?.charAt(0)||'؟';return <div className="min-h-screen bg-neutral-50 flex"><aside className={'fixed lg:sticky top-0 right-0 z-40 h-screen w-72 bg-primary-900 text-white flex-col lg:flex '+(sidebarOpen?'flex translate-x-0':'hidden lg:flex translate-x-full lg:translate-x-0')}><div className="flex items-center gap-3 px-6 py-5 border-b border-primary-800/50"><div className="p-2 rounded-xl bg-accent-500/20 text-accent-300"><Scale size={24}/></div><div><h1 className="text-lg font-bold">ميزان AI</h1><p className="text-xs text-primary-300">إدارة خدمات المياه</p></div><button aria-label="إغلاق قائمة التنقل" onClick={()=>setSidebarOpen(false)} className="mr-auto lg:hidden"><X size={20}/></button></div><nav className="flex-1 overflow-y-auto px-3 py-4 space-y-1">{visibleNav.map(i=>{const Icon=i.icon;return <button key={i.id} aria-current={activePage===i.id?'page':undefined} onClick={()=>handleNavigate(i.id)} className={'w-full flex items-center gap-3 px-4 py-3 rounded-xl text-sm font-medium '+(activePage===i.id?'bg-blue-700 text-white':'text-primary-200 hover:bg-primary-800/60')}><Icon size={20}/><span>{i.label}</span></button>})}</nav><div className="px-4 py-4 border-t border-primary-800/50"><div className="bg-primary-800/40 rounded-xl p-3 flex items-center gap-3"><div className="w-9 h-9 rounded-full bg-primary-600 text-white flex items-center justify-center">{userInitial}</div><div><p className="text-sm font-semibold text-white truncate">{profile?.full_name||'مستخدم'}</p><p className="text-xs text-primary-300">{profile?roleLabels[profile.role as UserRole]:''}</p></div></div></div></aside>{sidebarOpen&&<div className="fixed inset-0 z-30 bg-neutral-900/50 lg:hidden" onClick={()=>setSidebarOpen(false)}/>}<div className="flex-1 flex flex-col min-w-0"><header className="sticky top-0 z-20 bg-white/95 border-b border-neutral-200 px-4 lg:px-6 py-3 flex items-center gap-3"><button aria-label="فتح قائمة التنقل" onClick={()=>setSidebarOpen(true)} className="lg:hidden"><Menu size={22}/></button>{central?<div className="relative"><button onClick={()=>setProjectMenuOpen(!projectMenuOpen)} className="flex items-center gap-2 px-3 py-2"><Building2 size={16}/><span>{loading?'...':currentProject?.name_ar||'اختر مشروعاً'}</span><ChevronDown size={16}/></button>{projectMenuOpen&&<div className="absolute top-full right-0 z-40 bg-white rounded-xl shadow-xl border w-72 py-2">{projects.map(p=><button key={p.id} onClick={()=>{setCurrentProjectId(p.id);setProjectMenuOpen(false)}} className="w-full text-right px-4 py-2 hover:bg-neutral-50">{p.name_ar}</button>)}</div>}</div>:currentProject&&<div className="flex items-center gap-2 px-3 py-2"><Building2 size={16}/><span>{currentProject.name_ar}</span></div>}<div className="mr-auto flex items-center gap-2">{!central && <div className="relative">
  <button type="button" aria-label="تنبيهات المشروع" aria-expanded={notifOpen} aria-controls="project-notifications"
    onClick={() => setNotifOpen(!notifOpen)} className="relative p-2">
    <Bell size={20} />
    {unreadCount > 0 && <span className="absolute top-1 left-1 rounded-full bg-error-500 px-1 text-[10px] text-white">{unreadCount}</span>}
  </button>
  {notifOpen && <section id="project-notifications" aria-label="تنبيهات المشروع" className="absolute left-0 z-30 mt-2 w-64 max-h-80 overflow-y-auto rounded-lg border bg-white p-3 shadow-md">
    {notificationStatus === 'loading' && <p role="status">جاري تحميل التنبيهات…</p>}
    {notificationStatus === 'error' && <p role="alert">تعذر تحميل التنبيهات. أعد فتح القائمة للمحاولة.</p>}
    {notificationStatus === 'ready' && (notifications.length ? <ul className="space-y-2">
      {notifications.map(notification => <li key={notification.id} className="border-b pb-2 text-sm">
        <strong>{notification.title_ar}</strong>
        {notification.body_ar && <p>{notification.body_ar}</p>}
        <small>{formatRelativeTime(notification.created_at)}</small>
      </li>)}
    </ul> : <p>لا توجد تنبيهات لهذا المشروع.</p>)}
  </section>}
</div>}<div className="relative"><button aria-label="قائمة المستخدم" onClick={()=>setUserMenuOpen(!userMenuOpen)} className="flex items-center gap-2 p-1"><div className="w-9 h-9 rounded-full bg-primary-600 text-white flex items-center justify-center">{userInitial}</div><span className="hidden lg:block text-sm">{profile?.full_name||'مستخدم'}</span><ChevronDown size={16}/></button>{userMenuOpen&&<div className="absolute top-full left-0 z-40 bg-white rounded-xl shadow-xl border w-56 py-2"><div className="px-4 py-3 border-b"><p className="font-semibold">{profile?.full_name}</p></div><button onClick={()=>{onNavigate('settings');setUserMenuOpen(false)}} className="w-full text-right px-4 py-2">الإعدادات</button><button onClick={()=>signOut()} className="w-full text-right px-4 py-2 text-error-600">تسجيل الخروج</button></div>}</div></div></header><main className="flex-1 overflow-y-auto"><div className="p-4 lg:p-6 max-w-[1400px] mx-auto">{children}</div></main></div></div>}