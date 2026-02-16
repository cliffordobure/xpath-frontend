import DatabaseLib from 'better-sqlite3';
import * as path from 'path';
import { app } from 'electron';
import { createSchema } from './schema';

export class Database {
  private db: DatabaseLib.Database | null = null;
  private dbPath: string;

  constructor() {
    const userDataPath = app.getPath('userData');
    this.dbPath = path.join(userDataPath, 'xpath.db');
  }

  initialize() {
    this.db = new DatabaseLib(this.dbPath);
    this.db.pragma('journal_mode = WAL');
    this.db.pragma('foreign_keys = ON');
    
    // Create schema
    createSchema(this.db);
    
    console.log('Database initialized at:', this.dbPath);
  }

  query(sql: string, params?: any[]): any {
    if (!this.db) throw new Error('Database not initialized');
    const stmt = this.db.prepare(sql);
    return params ? stmt.all(params) : stmt.all();
  }

  execute(sql: string, params?: any[]): any {
    if (!this.db) throw new Error('Database not initialized');
    const stmt = this.db.prepare(sql);
    return params ? stmt.run(params) : stmt.run();
  }

  transaction(callback: () => void) {
    if (!this.db) throw new Error('Database not initialized');
    this.db.transaction(callback)();
  }

  close() {
    if (this.db) {
      this.db.close();
      this.db = null;
    }
  }

  getDatabase(): DatabaseLib.Database {
    if (!this.db) throw new Error('Database not initialized');
    return this.db;
  }
}

