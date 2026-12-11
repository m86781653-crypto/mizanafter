# G8 Backlog — Deferred Items from G7

## Code paths to revisit

- The `canManageWorkOrders` branch for `platform_admin` in `MaintenancePage.tsx` is unreachable under the current permission map. Revisit if that role gains Maintenance access.

## Environment

- PITR is disabled. Consider the Pro plan ($100/month planning estimate supplied for this review) for production resilience if data volume grows.
- The pg_dump strategy is deferred. Re-evaluate after three months of production operation.

## UI

- Complete Firefox verification within 30 days after deployment.
