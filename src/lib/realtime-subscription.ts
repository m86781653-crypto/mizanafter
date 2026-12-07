import type { RealtimeChannel } from '@supabase/supabase-js';

/** Refresh once on a subscription failure. Never log the server error or channel topic. */
export function subscribeWithRefresh(
  channel: RealtimeChannel,
  page: 'dashboard' | 'reports' | 'billing' | 'readings',
  refresh: () => void,
) {
  let active = true;
  let degraded = false;
  channel.subscribe((status) => {
    if (!active) return;
    if (status === 'SUBSCRIBED') {
      if (degraded) refresh();
      degraded = false;
    } else if ((status === 'CHANNEL_ERROR' || status === 'TIMED_OUT') && !degraded) {
      degraded = true;
      console.warn('Realtime subscription unavailable', { page, status });
      refresh();
    }
  });
  return () => { active = false; };
}
