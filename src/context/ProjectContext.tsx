import { createContext, useContext, useState, useEffect, type ReactNode } from 'react';
import { supabase } from '@/lib/supabase';
import { useAuth } from '@/context/AuthContext';
import type { Project } from '@/types';
import { loadProjectDirectory } from '@/lib/project-directory';

interface ProjectContextValue {
  currentProject: Project | null;
  projects: Project[];
  setCurrentProjectId: (id: string | null) => void;
  loading: boolean;
  refreshProjects: () => void;
  isCentralTenant: boolean;
}
const emptyProjects: Project[] = [];
const ProjectContext = createContext<ProjectContextValue | undefined>(undefined);

export function ProjectProvider({ children }: { children: ReactNode }) {
  const { profile } = useAuth();
  const [revision, setRevision] = useState(0);
  const [directory, setDirectory] = useState<{
    scope: string;
    projects: Project[];
    central: boolean;
    selectedId: string | null;
  }>();
  const scope = JSON.stringify([profile?.id, profile?.role, profile?.tenant_id, profile?.project_id]);
  const visible = directory?.scope === scope ? directory : undefined;
  const projects = visible?.projects ?? emptyProjects;
  const currentProject = projects.find(project => project.id === visible?.selectedId) ?? null;

  useEffect(() => {
    if (!profile) return;
    const controller = new AbortController();
    const { signal } = controller;
    void (async () => {
      try {
        const { data: tenant, error: tenantError } = profile.tenant_id
          ? await supabase.from('tenants').select('id,tenant_type').eq('id', profile.tenant_id)
            .abortSignal(signal).maybeSingle()
          : { data: null, error: null };
        if (tenantError) throw tenantError;
        if (signal.aborted) return;

        const central = profile.role === 'platform_admin' ||
          (profile.role === 'central_governance' && tenant?.tenant_type === 'main_tenant');
        let list: Project[];
        if (central) {
          const directoryScope = profile.role === 'platform_admin'
            ? { platform: true } as const
            : { parentTenantId: tenant!.id };
          list = await loadProjectDirectory(supabase, directoryScope, signal);
        } else if (profile.project_id && profile.role !== 'central_governance') {
          const { data, error } = await supabase.from('projects').select('*')
            .eq('id', profile.project_id).order('name_ar').abortSignal(signal);
          if (error) throw error;
          list = (data ?? []) as Project[];
        } else {
          list = [];
        }

        if (signal.aborted) return;
        const stored = localStorage.getItem('mizan_current_project_id');
        const selectedId = central
          ? (list.some(project => project.id === stored) ? stored : list[0]?.id ?? null)
          : list.find(project => project.id === profile.project_id)?.id ?? null;
        setDirectory({ scope, projects: list, central, selectedId });
        if (selectedId) localStorage.setItem('mizan_current_project_id', selectedId);
        else localStorage.removeItem('mizan_current_project_id');
      } catch {
        if (signal.aborted) return;
        console.error('Failed to load project directory');
        setDirectory({ scope, projects: [], central: false, selectedId: null });
      }
    })();
    return () => controller.abort();
  }, [profile, revision, scope]);

  const setCurrentProjectId = (id: string | null) => {
    if (!visible?.central || (id && !projects.some(project => project.id === id))) return;
    setDirectory(current => current?.scope === scope ? { ...current, selectedId: id } : current);
    if (id) localStorage.setItem('mizan_current_project_id', id);
    else localStorage.removeItem('mizan_current_project_id');
  };

  return (
    <ProjectContext.Provider value={{
      currentProject, projects, setCurrentProjectId, loading: !!profile && !visible,
      isCentralTenant: visible?.central ?? false, refreshProjects: () => setRevision(current => current + 1),
    }}>
      {children}
    </ProjectContext.Provider>
  );
}
export function useProject(){const ctx=useContext(ProjectContext);if(!ctx)throw new Error('useProject must be used within ProjectProvider');return ctx;}
