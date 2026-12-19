export function createDatabaseReadinessProbe(query?: () => Promise<unknown>): () => Promise<boolean> {
  return async () => {
    if (!query) return false;
    try {
      await query();
      return true;
    } catch {
      return false;
    }
  };
}
