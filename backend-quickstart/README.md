# LIMS Backend - Quick Start

## Installation

```bash
npm install
```

## Setup

1. Copy `.env.example` to `.env`
2. Update MongoDB URI in `.env`
3. Update JWT_SECRET to a secure random string

## Run

```bash
# Development (with auto-reload)
npm run dev

# Production
npm start
```

## API Base URL

```
http://localhost:3000/api
```

## First User Setup

After starting the server, create an admin user via MongoDB:

```javascript
// In MongoDB shell
use lims
db.users.insertOne({
  username: "admin",
  email: "admin@lims.com",
  passwordHash: "$2a$10$...", // Use bcrypt to hash your password
  fullName: "Admin User",
  role: "admin",
  isActive: true,
  createdAt: new Date(),
  updatedAt: new Date()
})
```

Or use the register endpoint (if you enable it for first-time setup).

## API Documentation

See `BACKEND_DOCUMENTATION.md` for complete API reference.
