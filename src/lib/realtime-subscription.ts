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
      if (degraded || page === 'dashboard') refresh();
      degraded = false;
    } else if ((status === 'CHANNEL_ERROR' || status === 'TIMED_OUT') && !degraded) {
      degraded = true;
      console.warn('Realtime subscription unavailable', { page, status });
      refresh();
    }
  });
  return () => { active = false; };
}

/** Set the verified session token before the first channel join. */
export function startAuthenticatedRealtime(
  client: Pick<import('@supabase/supabase-js').SupabaseClient, 'realtime'>,
  accessToken: string,
  subscribe: () => () => void,
) {
  let active = true;
  let stop: (() => void) | undefined;
  void client.realtime.setAuth(accessToken).then(() => {
    if (active) stop = subscribe();
  }).catch(() => {
    if (active) console.warn('Realtime session could not be initialized');
  });
  return () => {
    active = false;
    stop?.();
  };
}

/** Invalidation only. Authoritative values always come from the scoped RPC. */
export function watchProduction(
  client: Pick<import('@supabase/supabase-js').SupabaseClient, 'channel' | 'removeChannel'>,
  projectId: string,
  refresh: () => void,
) {
  let active = true;
  const channel = client.channel('mizan-metrics:' + projectId, { config: { private: true } })
    .on('broadcast', { event: 'production-changed' }, () => { if (active) refresh(); })
    .subscribe(status => {
      // Close the window between the first read and joining, including reconnects.
      if (active && status === 'SUBSCRIBED') refresh();
    });
  return () => {
    active = false;
    void client.removeChannel(channel);
  };
}
