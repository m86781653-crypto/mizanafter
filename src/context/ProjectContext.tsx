import { createContext, useContext, useState, useEffect, type ReactNode } from 'react';
import { supabase } from '@/lib/supabase';
import { useAuth } from '@/context/AuthContext';
import type { Project } from '@/types';

interface ProjectContextValue {
  currentProject: Project | null;
  projects: Project[];
  setCurrentProjectId: (id: string | null) => void;
  loading: boolean;
  refreshProjects: () => void;
  isCentralTenant: boolean;
}
const ProjectContext = createContext<ProjectContextValue | undefined>(undefined);

export function ProjectProvider({ children }: { children: ReactNode }) {
  const { profile } = useAuth();
  const [revision,setRevision] = useState(0);
  const [projects,setProjects] = useState<Project[]>([]);
  const [currentProject,setCurrentProject] = useState<Project|null>(null);
  const [loading,setLoading] = useState(true);
  const [projectId,setProjectId] = useState<string|null>(null);
  const [isCentralTenant,setIsCentralTenant] = useState(false);

  useEffect(() => {
    let alive = true;
    if (!profile) { setProjects([]); setCurrentProject(null); setProjectId(null); setIsCentralTenant(false); setLoading(false); return; }
    setLoading(true);
    (async () => {
      const { data: tenant } = profile.tenant_id
        ? await supabase.from('tenants').select('id,tenant_type,parent_tenant_id,status').eq('id',profile.tenant_id).maybeSingle()
        : { data: null };
      if (!alive) return;
      const central = profile.role === 'platform_admin' || (profile.role === 'central_governance' && tenant?.tenant_type === 'main_tenant');
      setIsCentralTenant(central);
      let list: Project[] = [];
      if (central) {
        let query = supabase.from('projects').select('*').order('name_ar');
        if (profile.role === 'central_governance') {
          const children = await supabase.from('tenants').select('id')
            .eq('tenant_type','sub_tenant').eq('parent_tenant_id',profile.tenant_id!);
          if (!alive) return;
          const ids = children.data?.map(child => child.id) ?? [];
          if (!ids.length) { setProjects([]); setCurrentProject(null); setLoading(false); return; }
          query = query.in('tenant_id',ids);
        }
        const { data, error } = await query;
        if (error) {
          console.error('Failed to load central governance projects:', error.message);
          setProjects([]);
          setCurrentProject(null);
          setLoading(false);
          return;
        }
        list = (data || []) as Project[];
      } else {
        const { data, error } = await supabase
          .from('projects')
          .select('*')
          .eq('id', profile.project_id || '')
          .order('name_ar');
        if (error) {
          console.error('Failed to load project:', error.message);
          setProjects([]);
          setCurrentProject(null);
          setLoading(false);
          return;
        }
        list = (data || []) as Project[];
      }
      if (!alive) return;
      setProjects(list);
      const stored = localStorage.getItem('mizan_current_project_id');
      const desired = central
        ? (projectId && list.some(p => p.id === projectId) ? projectId : stored && list.some(p => p.id === stored) ? stored : list[0]?.id || null)
        : profile.project_id;
      setProjectId(desired);
      setCurrentProject(list.find(p => p.id === desired) || null);
      if (desired) localStorage.setItem('mizan_current_project_id',desired); else localStorage.removeItem('mizan_current_project_id');
      setLoading(false);
    })();
    return () => { alive = false; };
  }, [profile,revision]);

  useEffect(() => { setCurrentProject(projects.find(x => x.id === projectId) || null); }, [projectId,projects]);

  const setCurrentProjectId = (id:string|null) => {
    if (!isCentralTenant) return;
    if (id && !projects.some(p => p.id === id)) return;
    setProjectId(id);
    if (id) localStorage.setItem('mizan_current_project_id',id); else localStorage.removeItem('mizan_current_project_id');
  };

  return <ProjectContext.Provider value={{currentProject,projects,setCurrentProjectId,loading,isCentralTenant,refreshProjects:()=>setRevision(current=>current+1)}}>{children}</ProjectContext.Provider>;
}
export function useProject(){const ctx=useContext(ProjectContext);if(!ctx)throw new Error('useProject must be used within ProjectProvider');return ctx;}
