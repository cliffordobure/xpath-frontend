# X-PATH Desktop LIMS

X-PATH is a desktop-based Histopathology Laboratory Information Management System (LIMS) that manages the entire lifecycle of a tissue biopsy case, from clinician order → laboratory processing → digital pathology → reporting → archiving.

## Features

- **Desktop-first**: Built with Electron for cross-platform support
- **Offline-first**: Works offline with automatic background sync when backend is available
- **Barcode-driven workflow**: Almost every action uses barcode scanning
- **Strict state-machine workflow**: Enforces proper workflow transitions
- **Immutable audit trail**: Complete traceability of all actions
- **Modular architecture**: Expandable beyond histopathology

## Technology Stack

- **Frontend**: React + TypeScript + Vite
- **Backend**: Electron + Node.js
- **Database**: SQLite (better-sqlite3) for offline-first storage
- **State Management**: Zustand
- **Data Fetching**: React Query

## Installation

### Prerequisites

- Node.js 18+ 
- npm or yarn

### Setup

1. Install dependencies:
```bash
npm install
```

2. Build the Electron main process:
```bash
npm run build
```

3. Run in development mode:
```bash
npm run dev
```

4. Build for production:
```bash
# Windows
npm run build:win

# macOS
npm run build:mac

# Linux
npm run build:linux
```

## Project Structure

```
xpath/
├── electron/          # Electron main process
│   ├── main.ts       # Main entry point
│   ├── database.ts   # Database management
│   ├── schema.ts     # Database schema
│   ├── sync.ts       # Sync service
│   └── state-machine.ts # Workflow state machine
├── src/              # React frontend
│   ├── components/   # Reusable components
│   ├── pages/        # Page components
│   ├── services/     # API services
│   └── store/        # State management
└── dist/             # Build output
```

## Core Modules

1. **Order & OCR**: Create orders manually or via image upload with OCR extraction
2. **Financial Control**: Payment processing and financial clearance
3. **Courier & Chain of Custody**: Track sample pickup and delivery
4. **Receiving & Accessioning**: Sample receipt and accession ID generation
5. **Histology Workflow**: Grossing, processing, embedding, sectioning, staining
6. **Digital Pathology**: Link whole slide images (WSI) to slides
7. **Pathologist Review**: Case workspace, reporting editor, digital sign-out
8. **Report Delivery**: Multiple delivery channels with audit logging
9. **Archiving & Disposal**: Location tracking and retention management

## Workflow States

The system enforces strict state transitions:

1. Order Created
2. Financial Hold
3. Financially Cleared
4. Sample In Transit
5. Received
6. Accessioned
7. Grossed
8. Processing
9. Embedded
10. Sectioned
11. Stained
12. Scanned (Digital)
13. Under Review
14. Reported
15. Released
16. Archived
17. Disposed

## Database

The application uses SQLite for local storage. The database is automatically created on first launch in the user's data directory:

- **Windows**: `%APPDATA%/x-path-lims/xpath.db`
- **macOS**: `~/Library/Application Support/x-path-lims/xpath.db`
- **Linux**: `~/.config/x-path-lims/xpath.db`

## Sync Configuration

The sync service is ready for backend integration. To configure:

1. Set the `SYNC_URL` environment variable or update `electron/sync.ts`
2. The sync service will automatically queue all database changes
3. When backend is available, it will sync in the background every 5 minutes

## Development

### Running in Development

```bash
npm run dev
```

This will:
- Start Vite dev server on http://localhost:5173
- Launch Electron with hot reload

### Building

```bash
npm run build
```

This compiles:
- TypeScript in `electron/` → `dist-electron/`
- React app → `dist/`

## User Roles

- **Clinician**: Creates orders, receives reports
- **Courier**: Handles pickup & delivery
- **Receiving Technician**: Accessioning
- **Histology Technician**: Grossing, processing, embedding, sectioning, staining
- **Pathologist**: Review, diagnosis, sign-out
- **Admin / Finance**: Billing, insurance, configuration
- **Archivist**: Storage & disposal tracking

## License

MIT

## Support

For issues and questions, please contact the development team.
