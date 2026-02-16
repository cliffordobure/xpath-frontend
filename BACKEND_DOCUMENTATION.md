# LIMS Backend API Documentation
## Node.js + MongoDB Implementation Guide

This document provides complete documentation for building a backend server to support the LIMS desktop application using Node.js and MongoDB.

---

## 📋 Table of Contents

1. [Project Setup](#project-setup)
2. [Database Schema (MongoDB)](#database-schema-mongodb)
3. [API Endpoints](#api-endpoints)
4. [Authentication & Authorization](#authentication--authorization)
5. [Data Models](#data-models)
6. [Implementation Guide](#implementation-guide)
7. [Integration with Flutter App](#integration-with-flutter-app)

---

## 🚀 Project Setup

### Prerequisites
- Node.js 18+ 
- MongoDB 6.0+
- npm or yarn

### Initialize Project

```bash
mkdir lims-backend
cd lims-backend
npm init -y
```

### Install Dependencies

```bash
npm install express mongoose cors dotenv bcryptjs jsonwebtoken express-validator
npm install --save-dev nodemon
```

### Project Structure

```
lims-backend/
├── src/
│   ├── models/
│   │   ├── Sample.js
│   │   ├── Aliquot.js
│   │   ├── WorkflowTemplate.js
│   │   ├── WorkflowTask.js
│   │   ├── WorkflowExecution.js
│   │   └── User.js
│   ├── routes/
│   │   ├── auth.js
│   │   ├── samples.js
│   │   ├── aliquots.js
│   │   ├── workflows.js
│   │   └── executions.js
│   ├── controllers/
│   │   ├── authController.js
│   │   ├── sampleController.js
│   │   ├── aliquotController.js
│   │   ├── workflowController.js
│   │   └── executionController.js
│   ├── middleware/
│   │   ├── auth.js
│   │   └── validation.js
│   ├── utils/
│   │   ├── database.js
│   │   └── helpers.js
│   └── server.js
├── .env
├── .gitignore
└── package.json
```

---

## 🗄️ Database Schema (MongoDB)

### 1. User Model

```javascript
{
  _id: ObjectId,
  username: String (unique, required),
  email: String (unique, required),
  passwordHash: String (required),
  fullName: String (required),
  role: String (enum: ['admin', 'technician', 'lab_manager', 'viewer'], default: 'technician'),
  isActive: Boolean (default: true),
  createdAt: Date,
  updatedAt: Date
}
```

### 2. Sample Model

```javascript
{
  _id: ObjectId,
  sampleId: String (unique, required, indexed),
  sampleType: String (required),
  patientId: String (optional, indexed),
  collectionDate: Date,
  receivedDate: Date,
  status: String (enum: ['active', 'archived', 'disposed'], default: 'active'),
  notes: String,
  createdBy: ObjectId (ref: 'User'),
  createdAt: Date,
  updatedAt: Date
}
```

### 3. Aliquot Model

```javascript
{
  _id: ObjectId,
  sampleId: ObjectId (ref: 'Sample', required, indexed),
  aliquotId: String (unique, required, indexed),
  volume: Number,
  volumeUnit: String (default: 'mL'),
  freezer: String,
  rack: String,
  box: String,
  position: String,
  status: String (enum: ['available', 'in_use', 'reserved', 'disposed'], default: 'available'),
  notes: String,
  createdBy: ObjectId (ref: 'User'),
  createdAt: Date,
  updatedAt: Date
}
```

### 4. WorkflowTemplate Model

```javascript
{
  _id: ObjectId,
  name: String (required),
  type: String (enum: ['checkIn', 'checkOut', 'subAliquoting', 'pooling', 'shipping', 'qualityControl', 'transfer'], required),
  description: String,
  userGroup: String,
  active: Boolean (default: true),
  tasks: [{
    name: String (required),
    type: String (enum: ['dataEntry', 'qcScan', 'positionChange', 'subAliquoting', 'pooling', 'review'], required),
    order: Number (required),
    required: Boolean (default: true),
    config: Object,
    description: String
  }],
  createdBy: ObjectId (ref: 'User'),
  createdAt: Date,
  updatedAt: Date
}
```

### 5. WorkflowExecution Model

```javascript
{
  _id: ObjectId,
  executionId: String (unique, required, indexed),
  templateId: ObjectId (ref: 'WorkflowTemplate', required, indexed),
  status: String (enum: ['pending', 'inProgress', 'completed', 'cancelled', 'failed'], default: 'pending'),
  userId: ObjectId (ref: 'User', indexed),
  userName: String,
  aliquotIds: [ObjectId] (ref: 'Aliquot', indexed),
  currentStep: Number (default: 0),
  data: Object, // Step-by-step data
  results: Object, // Final results
  startedAt: Date,
  completedAt: Date,
  errorMessage: String,
  createdAt: Date,
  updatedAt: Date
}
```

---

## 🔌 API Endpoints

### Base URL
```
http://localhost:3000/api
```

### Authentication Endpoints

#### POST `/api/auth/register`
Register a new user (admin only)

**Request Body:**
```json
{
  "username": "john_doe",
  "email": "john@example.com",
  "password": "securePassword123",
  "fullName": "John Doe",
  "role": "technician"
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "user": {
      "_id": "...",
      "username": "john_doe",
      "email": "john@example.com",
      "fullName": "John Doe",
      "role": "technician"
    },
    "token": "jwt_token_here"
  }
}
```

#### POST `/api/auth/login`
Login user

**Request Body:**
```json
{
  "username": "john_doe",
  "password": "securePassword123"
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "user": { ... },
    "token": "jwt_token_here"
  }
}
```

#### GET `/api/auth/me`
Get current user (requires auth)

---

### Sample Endpoints

#### GET `/api/samples`
Get all samples (with pagination and filters)

**Query Parameters:**
- `page`: Number (default: 1)
- `limit`: Number (default: 20)
- `search`: String (search in sampleId, patientId)
- `status`: String (filter by status)
- `sampleType`: String (filter by type)

**Response:**
```json
{
  "success": true,
  "data": {
    "samples": [...],
    "pagination": {
      "page": 1,
      "limit": 20,
      "total": 100,
      "pages": 5
    }
  }
}
```

#### GET `/api/samples/:id`
Get single sample by ID

#### POST `/api/samples`
Create new sample

**Request Body:**
```json
{
  "sampleId": "SAMPLE-001",
  "sampleType": "Blood",
  "patientId": "PAT-123",
  "collectionDate": "2024-01-15T10:00:00Z",
  "receivedDate": "2024-01-15T14:00:00Z",
  "notes": "Urgent processing required"
}
```

#### PUT `/api/samples/:id`
Update sample

#### DELETE `/api/samples/:id`
Delete sample (soft delete - sets status to 'archived')

---

### Aliquot Endpoints

#### GET `/api/aliquots`
Get all aliquots

**Query Parameters:**
- `page`, `limit`, `search` (same as samples)
- `sampleId`: ObjectId (filter by sample)
- `status`: String
- `freezer`: String

#### GET `/api/aliquots/:id`
Get single aliquot

#### POST `/api/aliquots`
Create new aliquot

**Request Body:**
```json
{
  "sampleId": "507f1f77bcf86cd799439011",
  "aliquotId": "ALQ-001",
  "volume": 5.5,
  "volumeUnit": "mL",
  "freezer": "FREEZER-01",
  "rack": "RACK-A",
  "box": "BOX-01",
  "position": "A1",
  "notes": "Primary aliquot"
}
```

#### PUT `/api/aliquots/:id`
Update aliquot (e.g., change position, status)

**Request Body:**
```json
{
  "freezer": "FREEZER-02",
  "rack": "RACK-B",
  "box": "BOX-05",
  "position": "B3",
  "status": "in_use"
}
```

#### GET `/api/aliquots/sample/:sampleId`
Get all aliquots for a specific sample

---

### Workflow Template Endpoints

#### GET `/api/workflows/templates`
Get all workflow templates

**Query Parameters:**
- `type`: String (filter by workflow type)
- `active`: Boolean (default: true)

#### GET `/api/workflows/templates/:id`
Get single template with tasks

#### POST `/api/workflows/templates`
Create workflow template (admin only)

**Request Body:**
```json
{
  "name": "Check Out - External Shipment",
  "type": "checkOut",
  "description": "Standard check out workflow for external shipments",
  "userGroup": "technicians",
  "tasks": [
    {
      "name": "Data Entry",
      "type": "dataEntry",
      "order": 1,
      "required": true,
      "description": "Enter shipping details"
    },
    {
      "name": "QC Verification",
      "type": "qcScan",
      "order": 2,
      "required": true,
      "description": "Scan barcodes to verify aliquots"
    },
    {
      "name": "Position Update",
      "type": "positionChange",
      "order": 3,
      "required": true,
      "description": "Remove from storage"
    },
    {
      "name": "Review",
      "type": "review",
      "order": 4,
      "required": true
    }
  ]
}
```

#### PUT `/api/workflows/templates/:id`
Update template

#### DELETE `/api/workflows/templates/:id`
Delete template (sets active: false)

---

### Workflow Execution Endpoints

#### GET `/api/workflows/executions`
Get all workflow executions

**Query Parameters:**
- `page`, `limit`
- `status`: String
- `userId`: ObjectId
- `templateId`: ObjectId
- `startDate`: Date
- `endDate`: Date

#### GET `/api/workflows/executions/:id`
Get single execution with full details

#### POST `/api/workflows/executions`
Start new workflow execution

**Request Body:**
```json
{
  "templateId": "507f1f77bcf86cd799439011",
  "aliquotIds": [
    "507f1f77bcf86cd799439012",
    "507f1f77bcf86cd799439013"
  ]
}
```

**Response:**
```json
{
  "success": true,
  "data": {
    "_id": "...",
    "executionId": "WF-1705123456789",
    "templateId": "...",
    "status": "inProgress",
    "currentStep": 0,
    "aliquotIds": [...],
    "createdAt": "2024-01-15T10:00:00Z"
  }
}
```

#### PUT `/api/workflows/executions/:id/step`
Update execution step

**Request Body:**
```json
{
  "step": 1,
  "stepData": {
    "notes": "Sample processed",
    "operator": "John Doe",
    "timestamp": "2024-01-15T10:30:00Z"
  }
}
```

#### PUT `/api/workflows/executions/:id/complete`
Complete workflow execution

**Request Body:**
```json
{
  "results": {
    "completedAt": "2024-01-15T11:00:00Z",
    "outputs": {
      "reportGenerated": true,
      "labelsGenerated": true
    }
  }
}
```

#### PUT `/api/workflows/executions/:id/cancel`
Cancel workflow execution

---

## 🔐 Authentication & Authorization

### JWT Token Structure

```javascript
{
  userId: ObjectId,
  username: String,
  role: String,
  iat: Number,
  exp: Number
}
```

### Middleware Usage

```javascript
// Protect routes
router.get('/protected', authenticate, controller.method);

// Admin only
router.post('/admin-only', authenticate, authorize('admin'), controller.method);

// Multiple roles
router.get('/lab-staff', authenticate, authorize(['admin', 'technician', 'lab_manager']), controller.method);
```

---

## 📦 Data Models (Mongoose Schemas)

### User Model (`src/models/User.js`)

```javascript
const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');

const userSchema = new mongoose.Schema({
  username: {
    type: String,
    required: true,
    unique: true,
    trim: true,
    lowercase: true
  },
  email: {
    type: String,
    required: true,
    unique: true,
    trim: true,
    lowercase: true
  },
  passwordHash: {
    type: String,
    required: true
  },
  fullName: {
    type: String,
    required: true
  },
  role: {
    type: String,
    enum: ['admin', 'technician', 'lab_manager', 'viewer'],
    default: 'technician'
  },
  isActive: {
    type: Boolean,
    default: true
  }
}, {
  timestamps: true
});

// Hash password before saving
userSchema.pre('save', async function(next) {
  if (!this.isModified('passwordHash')) return next();
  this.passwordHash = await bcrypt.hash(this.passwordHash, 10);
  next();
});

// Compare password method
userSchema.methods.comparePassword = async function(password) {
  return await bcrypt.compare(password, this.passwordHash);
};

module.exports = mongoose.model('User', userSchema);
```

### Sample Model (`src/models/Sample.js`)

```javascript
const mongoose = require('mongoose');

const sampleSchema = new mongoose.Schema({
  sampleId: {
    type: String,
    required: true,
    unique: true,
    index: true
  },
  sampleType: {
    type: String,
    required: true
  },
  patientId: {
    type: String,
    index: true
  },
  collectionDate: Date,
  receivedDate: Date,
  status: {
    type: String,
    enum: ['active', 'archived', 'disposed'],
    default: 'active'
  },
  notes: String,
  createdBy: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User'
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('Sample', sampleSchema);
```

### Aliquot Model (`src/models/Aliquot.js`)

```javascript
const mongoose = require('mongoose');

const aliquotSchema = new mongoose.Schema({
  sampleId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Sample',
    required: true,
    index: true
  },
  aliquotId: {
    type: String,
    required: true,
    unique: true,
    index: true
  },
  volume: Number,
  volumeUnit: {
    type: String,
    default: 'mL'
  },
  freezer: String,
  rack: String,
  box: String,
  position: String,
  status: {
    type: String,
    enum: ['available', 'in_use', 'reserved', 'disposed'],
    default: 'available'
  },
  notes: String,
  createdBy: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User'
  }
}, {
  timestamps: true
});

// Virtual for location string
aliquotSchema.virtual('location').get(function() {
  if (!this.freezer) return 'Not stored';
  return [this.freezer, this.rack, this.box, this.position]
    .filter(Boolean)
    .join(' / ');
});

module.exports = mongoose.model('Aliquot', aliquotSchema);
```

### WorkflowTemplate Model (`src/models/WorkflowTemplate.js`)

```javascript
const mongoose = require('mongoose');

const taskSchema = new mongoose.Schema({
  name: {
    type: String,
    required: true
  },
  type: {
    type: String,
    enum: ['dataEntry', 'qcScan', 'positionChange', 'subAliquoting', 'pooling', 'review'],
    required: true
  },
  order: {
    type: Number,
    required: true
  },
  required: {
    type: Boolean,
    default: true
  },
  config: mongoose.Schema.Types.Mixed,
  description: String
}, { _id: false });

const workflowTemplateSchema = new mongoose.Schema({
  name: {
    type: String,
    required: true
  },
  type: {
    type: String,
    enum: ['checkIn', 'checkOut', 'subAliquoting', 'pooling', 'shipping', 'qualityControl', 'transfer'],
    required: true
  },
  description: String,
  userGroup: String,
  active: {
    type: Boolean,
    default: true
  },
  tasks: [taskSchema],
  createdBy: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User'
  }
}, {
  timestamps: true
});

module.exports = mongoose.model('WorkflowTemplate', workflowTemplateSchema);
```

### WorkflowExecution Model (`src/models/WorkflowExecution.js`)

```javascript
const mongoose = require('mongoose');

const workflowExecutionSchema = new mongoose.Schema({
  executionId: {
    type: String,
    required: true,
    unique: true,
    index: true
  },
  templateId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'WorkflowTemplate',
    required: true,
    index: true
  },
  status: {
    type: String,
    enum: ['pending', 'inProgress', 'completed', 'cancelled', 'failed'],
    default: 'pending'
  },
  userId: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    index: true
  },
  userName: String,
  aliquotIds: [{
    type: mongoose.Schema.Types.ObjectId,
    ref: 'Aliquot',
    index: true
  }],
  currentStep: {
    type: Number,
    default: 0
  },
  data: mongoose.Schema.Types.Mixed, // Step data: { step_0: {...}, step_1: {...} }
  results: mongoose.Schema.Types.Mixed,
  startedAt: Date,
  completedAt: Date,
  errorMessage: String
}, {
  timestamps: true
});

// Generate execution ID before saving
workflowExecutionSchema.pre('save', function(next) {
  if (!this.executionId) {
    this.executionId = `WF-${Date.now()}`;
  }
  if (this.isNew && this.status === 'pending') {
    this.status = 'inProgress';
    this.startedAt = new Date();
  }
  next();
});

module.exports = mongoose.model('WorkflowExecution', workflowExecutionSchema);
```

---

## 🛠️ Implementation Guide

### 1. Server Setup (`src/server.js`)

```javascript
const express = require('express');
const mongoose = require('mongoose');
const cors = require('cors');
const dotenv = require('dotenv');

dotenv.config();

const app = express();

// Middleware
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Database connection
mongoose.connect(process.env.MONGODB_URI, {
  useNewUrlParser: true,
  useUnifiedTopology: true
})
.then(() => console.log('MongoDB connected'))
.catch(err => console.error('MongoDB connection error:', err));

// Routes
app.use('/api/auth', require('./routes/auth'));
app.use('/api/samples', require('./routes/samples'));
app.use('/api/aliquots', require('./routes/aliquots'));
app.use('/api/workflows', require('./routes/workflows'));
app.use('/api/executions', require('./routes/executions'));

// Error handling middleware
app.use((err, req, res, next) => {
  console.error(err.stack);
  res.status(err.status || 500).json({
    success: false,
    message: err.message || 'Internal server error'
  });
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`Server running on port ${PORT}`);
});
```

### 2. Environment Variables (`.env`)

```env
PORT=3000
MONGODB_URI=mongodb://localhost:27017/lims
JWT_SECRET=your_super_secret_jwt_key_here
JWT_EXPIRE=7d
NODE_ENV=development
```

### 3. Authentication Middleware (`src/middleware/auth.js`)

```javascript
const jwt = require('jsonwebtoken');
const User = require('../models/User');

const authenticate = async (req, res, next) => {
  try {
    const token = req.headers.authorization?.replace('Bearer ', '');
    
    if (!token) {
      return res.status(401).json({
        success: false,
        message: 'No token provided'
      });
    }

    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    const user = await User.findById(decoded.userId).select('-passwordHash');
    
    if (!user || !user.isActive) {
      return res.status(401).json({
        success: false,
        message: 'User not found or inactive'
      });
    }

    req.user = user;
    next();
  } catch (error) {
    res.status(401).json({
      success: false,
      message: 'Invalid token'
    });
  }
};

const authorize = (...roles) => {
  return (req, res, next) => {
    if (!roles.includes(req.user.role)) {
      return res.status(403).json({
        success: false,
        message: 'Access denied'
      });
    }
    next();
  };
};

module.exports = { authenticate, authorize };
```

### 4. Sample Controller Example (`src/controllers/sampleController.js`)

```javascript
const Sample = require('../models/Sample');

// Get all samples
exports.getAllSamples = async (req, res) => {
  try {
    const page = parseInt(req.query.page) || 1;
    const limit = parseInt(req.query.limit) || 20;
    const skip = (page - 1) * limit;

    const filter = {};
    if (req.query.search) {
      filter.$or = [
        { sampleId: { $regex: req.query.search, $options: 'i' } },
        { patientId: { $regex: req.query.search, $options: 'i' } }
      ];
    }
    if (req.query.status) filter.status = req.query.status;
    if (req.query.sampleType) filter.sampleType = req.query.sampleType;

    const [samples, total] = await Promise.all([
      Sample.find(filter)
        .populate('createdBy', 'username fullName')
        .sort({ createdAt: -1 })
        .skip(skip)
        .limit(limit),
      Sample.countDocuments(filter)
    ]);

    res.json({
      success: true,
      data: {
        samples,
        pagination: {
          page,
          limit,
          total,
          pages: Math.ceil(total / limit)
        }
      }
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message
    });
  }
};

// Create sample
exports.createSample = async (req, res) => {
  try {
    const sample = new Sample({
      ...req.body,
      createdBy: req.user._id
    });
    await sample.save();
    
    res.status(201).json({
      success: true,
      data: sample
    });
  } catch (error) {
    if (error.code === 11000) {
      return res.status(400).json({
        success: false,
        message: 'Sample ID already exists'
      });
    }
    res.status(500).json({
      success: false,
      message: error.message
    });
  }
};

// Get single sample
exports.getSample = async (req, res) => {
  try {
    const sample = await Sample.findById(req.params.id)
      .populate('createdBy', 'username fullName');
    
    if (!sample) {
      return res.status(404).json({
        success: false,
        message: 'Sample not found'
      });
    }

    res.json({
      success: true,
      data: sample
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message
    });
  }
};

// Update sample
exports.updateSample = async (req, res) => {
  try {
    const sample = await Sample.findByIdAndUpdate(
      req.params.id,
      req.body,
      { new: true, runValidators: true }
    );

    if (!sample) {
      return res.status(404).json({
        success: false,
        message: 'Sample not found'
      });
    }

    res.json({
      success: true,
      data: sample
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message
    });
  }
};

// Delete sample (soft delete)
exports.deleteSample = async (req, res) => {
  try {
    const sample = await Sample.findByIdAndUpdate(
      req.params.id,
      { status: 'archived' },
      { new: true }
    );

    if (!sample) {
      return res.status(404).json({
        success: false,
        message: 'Sample not found'
      });
    }

    res.json({
      success: true,
      message: 'Sample archived successfully'
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message
    });
  }
};
```

### 5. Workflow Execution Controller (`src/controllers/executionController.js`)

```javascript
const WorkflowExecution = require('../models/WorkflowExecution');
const WorkflowTemplate = require('../models/WorkflowTemplate');
const Aliquot = require('../models/Aliquot');

// Start execution
exports.startExecution = async (req, res) => {
  try {
    const { templateId, aliquotIds } = req.body;

    // Verify template exists
    const template = await WorkflowTemplate.findById(templateId);
    if (!template || !template.active) {
      return res.status(404).json({
        success: false,
        message: 'Workflow template not found or inactive'
      });
    }

    // Verify aliquots exist
    const aliquots = await Aliquot.find({ _id: { $in: aliquotIds } });
    if (aliquots.length !== aliquotIds.length) {
      return res.status(400).json({
        success: false,
        message: 'One or more aliquots not found'
      });
    }

    const execution = new WorkflowExecution({
      templateId,
      aliquotIds,
      userId: req.user._id,
      userName: req.user.username,
      status: 'inProgress',
      startedAt: new Date()
    });

    await execution.save();

    res.status(201).json({
      success: true,
      data: execution
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message
    });
  }
};

// Update step
exports.updateStep = async (req, res) => {
  try {
    const { step, stepData } = req.body;
    const execution = await WorkflowExecution.findById(req.params.id);

    if (!execution) {
      return res.status(404).json({
        success: false,
        message: 'Execution not found'
      });
    }

    if (execution.status !== 'inProgress') {
      return res.status(400).json({
        success: false,
        message: 'Execution is not in progress'
      });
    }

    // Update step data
    execution.data = execution.data || {};
    execution.data[`step_${step}`] = stepData;
    execution.currentStep = step;
    await execution.save();

    res.json({
      success: true,
      data: execution
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message
    });
  }
};

// Complete execution
exports.completeExecution = async (req, res) => {
  try {
    const execution = await WorkflowExecution.findById(req.params.id);

    if (!execution) {
      return res.status(404).json({
        success: false,
        message: 'Execution not found'
      });
    }

    execution.status = 'completed';
    execution.completedAt = new Date();
    execution.results = req.body.results || {};
    await execution.save();

    // Update aliquot statuses if needed
    // This depends on workflow type - implement as needed

    res.json({
      success: true,
      data: execution
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: error.message
    });
  }
};
```

### 6. Routes Example (`src/routes/samples.js`)

```javascript
const express = require('express');
const router = express.Router();
const { authenticate, authorize } = require('../middleware/auth');
const sampleController = require('../controllers/sampleController');

router.get('/', authenticate, sampleController.getAllSamples);
router.get('/:id', authenticate, sampleController.getSample);
router.post('/', authenticate, sampleController.createSample);
router.put('/:id', authenticate, sampleController.updateSample);
router.delete('/:id', authenticate, sampleController.deleteSample);

module.exports = router;
```

---

## 🔗 Integration with Flutter App

### Update Flutter HTTP Service

Create `lib/services/api_service.dart`:

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl = 'http://localhost:3000/api';
  String? _token;

  Future<String?> getToken() async {
    if (_token != null) return _token;
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    return _token;
  }

  Future<Map<String, String>> getHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // Samples
  Future<List<dynamic>> getSamples({int page = 1, int limit = 20}) async {
    final response = await http.get(
      Uri.parse('$baseUrl/samples?page=$page&limit=$limit'),
      headers: await getHeaders(),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data['data']['samples'];
    }
    throw Exception('Failed to load samples');
  }

  Future<dynamic> createSample(Map<String, dynamic> sampleData) async {
    final response = await http.post(
      Uri.parse('$baseUrl/samples'),
      headers: await getHeaders(),
      body: json.encode(sampleData),
    );
    if (response.statusCode == 201) {
      return json.decode(response.body)['data'];
    }
    throw Exception('Failed to create sample');
  }

  // Aliquots
  Future<List<dynamic>> getAliquots({int page = 1, int limit = 20}) async {
    final response = await http.get(
      Uri.parse('$baseUrl/aliquots?page=$page&limit=$limit'),
      headers: await getHeaders(),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data['data']['aliquots'];
    }
    throw Exception('Failed to load aliquots');
  }

  // Workflow Executions
  Future<dynamic> startExecution({
    required String templateId,
    required List<String> aliquotIds,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/workflows/executions'),
      headers: await getHeaders(),
      body: json.encode({
        'templateId': templateId,
        'aliquotIds': aliquotIds,
      }),
    );
    if (response.statusCode == 201) {
      return json.decode(response.body)['data'];
    }
    throw Exception('Failed to start execution');
  }

  Future<dynamic> updateExecutionStep({
    required String executionId,
    required int step,
    required Map<String, dynamic> stepData,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/workflows/executions/$executionId/step'),
      headers: await getHeaders(),
      body: json.encode({
        'step': step,
        'stepData': stepData,
      }),
    );
    if (response.statusCode == 200) {
      return json.decode(response.body)['data'];
    }
    throw Exception('Failed to update step');
  }
}
```

---

## 📝 Quick Start Commands

```bash
# Install dependencies
npm install

# Start MongoDB (if running locally)
mongod

# Start development server
npm run dev

# Or start production
npm start
```

### Package.json Scripts

```json
{
  "scripts": {
    "start": "node src/server.js",
    "dev": "nodemon src/server.js",
    "test": "jest"
  }
}
```

---

## 🔒 Security Best Practices

1. **Password Hashing**: Always use bcrypt with salt rounds ≥ 10
2. **JWT Expiration**: Set reasonable expiration times (7 days max)
3. **Input Validation**: Use express-validator for all inputs
4. **Rate Limiting**: Implement rate limiting for auth endpoints
5. **CORS**: Configure CORS properly for production
6. **Environment Variables**: Never commit `.env` files
7. **MongoDB Injection**: Use parameterized queries (Mongoose handles this)
8. **HTTPS**: Always use HTTPS in production

---

## 📊 Database Indexes

Create indexes for performance:

```javascript
// In MongoDB shell or migration script
db.samples.createIndex({ sampleId: 1 }, { unique: true });
db.samples.createIndex({ patientId: 1 });
db.samples.createIndex({ status: 1 });

db.aliquots.createIndex({ aliquotId: 1 }, { unique: true });
db.aliquots.createIndex({ sampleId: 1 });
db.aliquots.createIndex({ status: 1 });
db.aliquots.createIndex({ freezer: 1, rack: 1, box: 1 });

db.workflowexecutions.createIndex({ executionId: 1 }, { unique: true });
db.workflowexecutions.createIndex({ templateId: 1 });
db.workflowexecutions.createIndex({ userId: 1 });
db.workflowexecutions.createIndex({ status: 1 });
db.workflowexecutions.createIndex({ createdAt: -1 });
```

---

This documentation provides everything needed to build a complete Node.js + MongoDB backend for your LIMS system. Start with the setup, implement the models, then build the controllers and routes following the patterns shown.
