// In-flight requests are transient. Only these three states go to disk.
enum SyncStatus { pending, failed, synced }
