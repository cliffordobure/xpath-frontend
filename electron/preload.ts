import { contextBridge, ipcRenderer } from 'electron';

contextBridge.exposeInMainWorld('electronAPI', {
  // Database operations
  dbQuery: (sql: string, params?: any[]) => ipcRenderer.invoke('db:query', sql, params),
  dbExecute: (sql: string, params?: any[]) => ipcRenderer.invoke('db:execute', sql, params),
  
  // Sync operations
  syncStatus: () => ipcRenderer.invoke('sync:status'),
  syncStart: () => ipcRenderer.invoke('sync:start'),
  syncStop: () => ipcRenderer.invoke('sync:stop'),
  syncNow: () => ipcRenderer.invoke('sync:sync-now'),
});

declare global {
  interface Window {
    electronAPI: {
      dbQuery: (sql: string, params?: any[]) => Promise<any>;
      dbExecute: (sql: string, params?: any[]) => Promise<any>;
      syncStatus: () => Promise<any>;
      syncStart: () => Promise<any>;
      syncStop: () => Promise<any>;
      syncNow: () => Promise<any>;
    };
  }
}

