export const permissionCacheKey = (userId: string) => `mizan_permissions_${userId}`;

export function readCachedPermissions(userId: string): string[] | null {
  try {
    const raw = localStorage.getItem(permissionCacheKey(userId));
    const codes: unknown = raw === null ? null : JSON.parse(raw);
    return Array.isArray(codes) && codes.every(code => typeof code === 'string' && code.trim())
      ? codes : null;
  } catch {
    return null;
  }
}
