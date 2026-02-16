import { Database } from './database';

export class SyncService {
  private db: Database;
  private syncInterval: NodeJS.Timeout | null = null;
  private isSyncing: boolean = false;
  private syncUrl: string | null = null;

  constructor(db: Database) {
    this.db = db;
    // Sync URL will be configured when backend is ready
    this.syncUrl = process.env.SYNC_URL || null;
  }

  async getStatus() {
    const pendingCount = this.db.query(
      'SELECT COUNT(*) as count FROM sync_queue WHERE status = ?',
      ['pending']
    )[0]?.count || 0;

    return {
      isRunning: this.syncInterval !== null,
      isSyncing: this.isSyncing,
      pendingCount,
      syncUrl: this.syncUrl,
    };
  }

  async start() {
    if (this.syncInterval) {
      return { success: false, message: 'Sync already running' };
    }

    // Sync every 5 minutes
    this.syncInterval = setInterval(() => {
      this.syncNow();
    }, 5 * 60 * 1000);

    // Initial sync
    await this.syncNow();

    return { success: true, message: 'Sync started' };
  }

  async stop() {
    if (this.syncInterval) {
      clearInterval(this.syncInterval);
      this.syncInterval = null;
    }
    return { success: true, message: 'Sync stopped' };
  }

  async syncNow() {
    if (this.isSyncing) {
      return { success: false, message: 'Sync already in progress' };
    }

    if (!this.syncUrl) {
      // Backend not configured yet, just queue items
      return { success: true, message: 'Backend not configured, items queued locally' };
    }

    this.isSyncing = true;

    try {
      const pendingItems = this.db.query(
        'SELECT * FROM sync_queue WHERE status = ? ORDER BY created_at LIMIT 100',
        ['pending']
      );

      for (const item of pendingItems) {
        try {
          // Update status to syncing
          this.db.execute(
            'UPDATE sync_queue SET status = ?, retry_count = ? WHERE id = ?',
            ['syncing', item.retry_count, item.id]
          );

          // Attempt to sync to backend
          const response = await fetch(`${this.syncUrl}/api/sync`, {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({
              table: item.table_name,
              operation: item.operation,
              recordId: item.record_id,
              data: JSON.parse(item.data),
            }),
          });

          if (response.ok) {
            // Mark as synced
            this.db.execute(
              'UPDATE sync_queue SET status = ?, synced_at = CURRENT_TIMESTAMP WHERE id = ?',
              ['synced', item.id]
            );
          } else {
            throw new Error(`HTTP ${response.status}: ${response.statusText}`);
          }
        } catch (error: any) {
          const retryCount = item.retry_count + 1;
          const maxRetries = 5;

          if (retryCount >= maxRetries) {
            this.db.execute(
              'UPDATE sync_queue SET status = ?, error_message = ? WHERE id = ?',
              ['failed', error.message, item.id]
            );
          } else {
            this.db.execute(
              'UPDATE sync_queue SET status = ?, retry_count = ?, error_message = ? WHERE id = ?',
              ['pending', retryCount, error.message, item.id]
            );
          }
        }
      }

      return { success: true, message: `Synced ${pendingItems.length} items` };
    } catch (error: any) {
      return { success: false, message: error.message };
    } finally {
      this.isSyncing = false;
    }
  }

  // Queue a record for sync
  queueForSync(tableName: string, recordId: number, operation: 'insert' | 'update' | 'delete', data: any) {
    this.db.execute(
      `INSERT INTO sync_queue (table_name, record_id, operation, data, status)
       VALUES (?, ?, ?, ?, 'pending')`,
      [tableName, recordId, operation, JSON.stringify(data)]
    );
  }
}

