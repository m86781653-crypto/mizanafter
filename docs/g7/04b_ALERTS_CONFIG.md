# G7 Alert Channels

## Routing

| Event | Channel | Who receives |
|---|---|---|
| Any 5xx on an affected RPC | Automated Email | Owner |
| More than five consecutive errors for one affected RPC | Automated Email | Owner |
| Deployment milestones | WhatsApp, sent manually | PMs, OMs and Ops |
| Success or rollback | Email and manual WhatsApp | All affected users and Ops |

## Email activation

1. In the Supabase Dashboard, open **Authentication → Emails → SMTP Settings**. If the project uses custom Auth mail, enable custom SMTP with the approved sending domain and provider settings. With Resend, verify the sending domain in Resend and use its issued SMTP settings. Keep the secret in the provider or Dashboard.
2. In the approved mail sender, create the PM/OM/Ops audience using verified profile addresses and the approved Ops list. Schedule the T‑24h template only after the Owner verifies the audience and timing. SMTP settings for Auth do not send release messages or gateway alerts by themselves.
3. In the approved gateway log monitoring service, configure the six RPC routes from [04a](04a_MONITORING_DASHBOARDS_CONFIG.md). Connect the APIGateway log stream through the project's supported log export or drain. Check plan availability before choosing a route.
4. Configure an immediate Owner email for every observed 5xx. Configure a separate rule for the sixth consecutive 5xx on the same RPC, reset by the next non-5xx response for that RPC. Use event time plus a stable event ID to order and deduplicate events. In the alert, include the function, time, status and correlation ID when available. Exclude tokens and payloads.
5. In staging, send one test message to the Owner and verify receipt of both rule types using controlled synthetic events. Verify the selected recipients for milestone emails. Record the sender, logs source, recipient roster and receipt times in the deployment log.

**State:** configuration documented. Active delivery, log ingestion and alert receipt remain to be verified by the Owner. Allow about 15 minutes when provider access and the sender domain are already approved.

## WhatsApp

- Group: **ميزان — نشر الصيانة**
- Expected members: مفيد السلامي، نزار السلامي، مدراء المشاريع، مسؤولو التشغيل والصيانة، وفريق العمليات المعني.
- Timing: T‑24h on Thursday 2026-12-17 at 02:00 Aden, kickoff, each successful gate, and confirmed completion or rollback.
- The Owner sends the messages manually from [the ready-to-copy templates](06a_COMMUNICATION_TEMPLATES.md).
