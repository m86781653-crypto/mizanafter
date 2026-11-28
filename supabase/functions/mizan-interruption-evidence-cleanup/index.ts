import { withSupabase } from 'npm:@supabase/server';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });

type CleanupClaim = {
  status: string;
  intent_id?: string;
  object_path?: string;
  claim_token?: string;
};

export default {
  fetch: withSupabase({ auth: 'user' }, async (req, ctx) => {
    if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
    if (req.method !== 'POST') return json({ error: 'POST required' }, 405);
    if (!ctx.userClaims?.sub) return json({ error: 'المصادقة مطلوبة' }, 401);

    const body = await req.json().catch(() => ({}));
    if (typeof body.intent_id !== 'string' || !body.intent_id.trim()) {
      return json({ error: 'intent_id مطلوب' }, 400);
    }

    const intentId = body.intent_id.trim();
    const { data: claimData, error: claimError } = await ctx.supabase.rpc(
      'mizan_claim_interruption_evidence_upload_cleanup',
      { p_intent_id: intentId },
    );
    if (claimError) return json({ error: 'تعذر التحقق من أهلية تنظيف دليل التوقف' }, 409);

    const claim = claimData as CleanupClaim | null;
    if (!claim || claim.status !== 'claimed' || !claim.object_path || !claim.claim_token) {
      return json({ status: claim?.status ?? 'not_claimed', intent_id: intentId });
    }

    // The database claim is the only source of the object path. The caller cannot supply a path.
    // Inspect the current version first; when versioning is enabled, remove only that exact version.
    const { data: objectInfo, error: infoError } = await ctx.supabase.storage
      .from('meter-readings')
      .info(claim.object_path);

    if (infoError || !objectInfo) {
      await ctx.supabase.rpc('mizan_fail_interruption_evidence_upload_cleanup', {
        p_intent_id: intentId,
        p_claim_token: claim.claim_token,
        p_error: infoError?.message ?? 'STORAGE_OBJECT_INFO_UNAVAILABLE',
      });
      return json({ error: 'تعذر التحقق من إصدار الملف الحالي؛ لم يُنفذ الحذف' }, 502);
    }

    const versionInfo = objectInfo as unknown as { version?: string; isVersioned?: boolean; isDeleteMarker?: boolean };
    if (versionInfo.isDeleteMarker) {
      await ctx.supabase.rpc('mizan_fail_interruption_evidence_upload_cleanup', {
        p_intent_id: intentId,
        p_claim_token: claim.claim_token,
        p_error: 'CURRENT_STORAGE_VERSION_IS_DELETE_MARKER',
      });
      return json({ error: 'الإصدار الحالي علامة حذف؛ يلزم فحص الإصدارات السابقة يدوياً' }, 409);
    }
    if (!versionInfo.version && versionInfo.isVersioned !== false) {
      await ctx.supabase.rpc('mizan_fail_interruption_evidence_upload_cleanup', {
        p_intent_id: intentId,
        p_claim_token: claim.claim_token,
        p_error: 'STORAGE_VERSION_STATE_UNVERIFIED',
      });
      return json({ error: 'حالة إصدار Storage غير مؤكدة؛ لم يُنفذ الحذف' }, 409);
    }

    // With versioning enabled, deleting by path would add a marker and retain the prior version.
    // Delete only the identified current version; if an older version becomes current, the
    // database completion check will fail closed and require a separate review.
    const removeTarget = versionInfo.version
      ? [{ path: claim.object_path, versionId: versionInfo.version }]
      : [claim.object_path];

    const { error: removeError } = await ctx.supabase.storage
      .from('meter-readings')
      .remove(removeTarget);

    if (removeError) {
      await ctx.supabase.rpc('mizan_fail_interruption_evidence_upload_cleanup', {
        p_intent_id: intentId,
        p_claim_token: claim.claim_token,
        p_error: removeError.message,
      });
      return json({ error: 'تعذر حذف الإصدار المحدد عبر Storage API؛ سُجلت محاولة التنظيف للفحص أو الإعادة' }, 502);
    }

    const { data: completed, error: completeError } = await ctx.supabase.rpc(
      'mizan_complete_interruption_evidence_upload_cleanup',
      {
        p_intent_id: intentId,
        p_claim_token: claim.claim_token,
      },
    );

    if (completeError) {
      // Do not release the claim: Storage may already have deleted the object.
      // A retry can reconcile the object state after the lease expires.
      return json({ status: 'delete_submitted_completion_unconfirmed', intent_id: intentId }, 502);
    }

    return json(completed ?? { status: 'completion_unconfirmed', intent_id: intentId });
  }),
};
