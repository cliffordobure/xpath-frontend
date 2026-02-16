import { app, BrowserWindow, ipcMain } from 'electron';
import * as path from 'path';
import { Database } from './database';
import { SyncService } from './sync';

let mainWindow: BrowserWindow | null = null;
let db: Database | null = null;
let syncService: SyncService | null = null;

function createWindow() {
  mainWindow = new BrowserWindow({
    width: 1400,
    height: 900,
    webPreferences: {
      preload: path.join(__dirname, 'preload.js'),
      nodeIntegration: false,
      contextIsolation: true,
    },
    icon: path.join(__dirname, '../assets/icon.png'),
  });

  if (process.env.NODE_ENV === 'development') {
    mainWindow.loadURL('http://localhost:5173');
    mainWindow.webContents.openDevTools();
  } else {
    mainWindow.loadFile(path.join(__dirname, '../dist/index.html'));
  }

  mainWindow.on('closed', () => {
    mainWindow = null;
  });
}

app.whenReady().then(() => {
  // Initialize database
  db = new Database();
  db.initialize();
  
  // Initialize sync service
  syncService = new SyncService(db);
  
  // Setup IPC handlers
  setupIpcHandlers();
  
  createWindow();

  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) {
      createWindow();
    }
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') {
    app.quit();
  }
});

app.on('before-quit', () => {
  if (db) {
    db.close();
  }
});

function setupIpcHandlers() {
  if (!db || !syncService) return;

  // Database operations
  ipcMain.handle('db:query', async (_, sql: string, params?: any[]) => {
    return db!.query(sql, params);
  });

  ipcMain.handle('db:execute', async (_, sql: string, params?: any[]) => {
    return db!.execute(sql, params);
  });

  // Sync operations
  ipcMain.handle('sync:status', async () => {
    return syncService!.getStatus();
  });

  ipcMain.handle('sync:start', async () => {
    return syncService!.start();
  });

  ipcMain.handle('sync:stop', async () => {
    return syncService!.stop();
  });

  ipcMain.handle('sync:sync-now', async () => {
    return syncService!.syncNow();
  });
}

