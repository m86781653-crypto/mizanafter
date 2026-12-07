import { expect, test } from 'bun:test';
import type { RealtimeChannel } from '@supabase/supabase-js';
import { subscribeWithRefresh } from './realtime-subscription';

test('Realtime fallback refreshes once per outage and ignores callbacks after cleanup', () => {
  let notify: ((status: 'CHANNEL_ERROR' | 'TIMED_OUT' | 'SUBSCRIBED', error?: Error) => void) | undefined;
  const channel = { subscribe(callback: typeof notify) { notify = callback; } } as unknown as RealtimeChannel;
  let refreshes = 0;
  const warn = console.warn;
  const warnings: unknown[][] = [];
  console.warn = (...args) => { warnings.push(args); };
  try {
    const stop = subscribeWithRefresh(channel, 'dashboard', () => { refreshes++; });
    notify!('CHANNEL_ERROR', new Error('private project and connection detail'));
    notify!('TIMED_OUT');
    expect(refreshes).toBe(1);
    expect(warnings).toEqual([['Realtime subscription unavailable', { page: 'dashboard', status: 'CHANNEL_ERROR' }]]);
    notify!('SUBSCRIBED');
    expect(refreshes).toBe(2);
    stop();
    notify!('CHANNEL_ERROR');
    expect(refreshes).toBe(2);
  } finally {
    console.warn = warn;
  }
});
