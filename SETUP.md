# X-PATH LIMS Setup Guide

## Quick Start

1. **Install Dependencies**
   ```bash
   npm install
   ```

2. **Build Electron Main Process**
   ```bash
   npm run build
   ```
   This compiles the TypeScript in the `electron/` folder to `dist-electron/`.

3. **Run in Development**
   ```bash
   npm run dev
   ```
   This will:
   - Start the Vite dev server on http://localhost:5173
   - Launch Electron with hot reload enabled

## Building for Production

### Windows
```bash
npm run build:win
```
Creates a Windows installer in the `release/` folder.

### macOS
```bash
npm run build:mac
```
Creates a macOS DMG in the `release/` folder.

### Linux
```bash
npm run build:linux
```
Creates a Linux AppImage in the `release/` folder.

## Database

The SQLite database is automatically created on first launch in:
- **Windows**: `%APPDATA%/x-path-lims/xpath.db`
- **macOS**: `~/Library/Application Support/x-path-lims/xpath.db`
- **Linux**: `~/.config/x-path-lims/xpath.db`

## Sync Configuration

To enable cloud sync when your backend is ready:

1. Set the `SYNC_URL` environment variable:
   ```bash
   # Windows
   set SYNC_URL=https://your-backend-url.com
   
   # macOS/Linux
   export SYNC_URL=https://your-backend-url.com
   ```

2. Or update `electron/sync.ts` directly:
   ```typescript
   this.syncUrl = 'https://your-backend-url.com';
   ```

3. The sync service will automatically:
   - Queue all database changes
   - Sync every 5 minutes when backend is available
   - Retry failed syncs up to 5 times

## Troubleshooting

### Database Errors
- Ensure `better-sqlite3` native module is built correctly
- On Windows, you may need Visual Studio Build Tools
- On macOS/Linux, ensure Python and build tools are installed

### Electron Not Launching
- Check that `dist-electron/main.js` exists after building
- Ensure all dependencies are installed: `npm install`

### Sync Not Working
- Check that `SYNC_URL` is set correctly
- Verify backend API endpoint: `POST /api/sync`
- Check browser console for error messages

## Development Tips

- Use React DevTools in Electron (already enabled in dev mode)
- Database changes are logged to console
- Workflow state transitions are enforced - check console for validation errors
- All actions are logged to `workflow_events` table for audit trail

