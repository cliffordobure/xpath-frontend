/// <reference types="vite/client" />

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

