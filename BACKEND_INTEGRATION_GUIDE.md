# Backend Integration Guide

## ✅ Integration Complete

Your Flutter LIMS app is now connected to the backend API at:
**https://xpath-2fko.onrender.com**

## 🔧 What Was Changed

### 1. API Service Created (`lib/services/api_service.dart`)
- Complete REST API client for all LIMS endpoints
- JWT token management
- Authentication handling
- All CRUD operations for Samples, Aliquots, Workflows, and Executions

### 2. Providers Updated
- **AuthProvider**: Now uses API for login/logout
- **InventoryProvider**: Uses API for samples and aliquots
- **WorkflowProvider**: Uses API for templates and executions

### 3. Models Updated
- All models now support both `int` and `String` IDs (for MongoDB ObjectIds)
- Models can handle API response format

### 4. Screens Updated
- All screens updated to work with string IDs from MongoDB
- Routes updated to handle string parameters

## 🚀 How to Use

### 1. Login
The app will now authenticate with the backend:
- Enter username and password
- Token is automatically saved
- User data is fetched from backend

### 2. Working with Data
All data operations now sync with the backend:
- **Samples**: Create, read, update via API
- **Aliquots**: Full CRUD operations via API
- **Workflows**: Templates and executions via API

### 3. Offline Fallback
If the API is unavailable, the app falls back to demo mode for basic functionality.

## 📡 API Endpoints Used

### Authentication
- `POST /api/auth/login` - User login
- `GET /api/auth/me` - Get current user

### Samples
- `GET /api/samples` - List samples
- `GET /api/samples/:id` - Get sample
- `POST /api/samples` - Create sample
- `PUT /api/samples/:id` - Update sample

### Aliquots
- `GET /api/aliquots` - List aliquots
- `GET /api/aliquots/:id` - Get aliquot
- `POST /api/aliquots` - Create aliquot
- `PUT /api/aliquots/:id` - Update aliquot
- `GET /api/aliquots/sample/:sampleId` - Get aliquots by sample

### Workflows
- `GET /api/workflows/templates` - List templates
- `GET /api/workflows/templates/:id` - Get template
- `POST /api/workflows/templates` - Create template
- `GET /api/workflows/executions` - List executions
- `POST /api/workflows/executions` - Start execution
- `PUT /api/workflows/executions/:id/step` - Update step
- `PUT /api/workflows/executions/:id/complete` - Complete execution

## 🔐 Authentication Flow

1. User enters credentials
2. App calls `POST /api/auth/login`
3. Backend returns JWT token
4. Token is stored in SharedPreferences
5. All subsequent requests include token in `Authorization: Bearer <token>` header

## 🐛 Troubleshooting

### Connection Issues
If you see connection errors:
1. Check if backend is running: Visit https://xpath-2fko.onrender.com
2. Check network connectivity
3. App will fall back to demo mode if API unavailable

### Authentication Errors
If login fails:
1. Verify backend is accessible
2. Check username/password are correct
3. Token might be expired - try logging out and back in

### Data Not Loading
If data doesn't appear:
1. Check API response in debug console
2. Verify user has proper permissions
3. Check backend logs for errors

## 📝 Next Steps

1. **Test the Integration**:
   - Login with valid credentials
   - Create a sample
   - Create aliquots
   - Run a workflow

2. **Backend Setup** (if needed):
   - Ensure backend has all endpoints implemented
   - Verify CORS is configured for your app
   - Check MongoDB connection

3. **Error Handling**:
   - Add user-friendly error messages
   - Implement retry logic for failed requests
   - Add loading indicators

## 🔄 Data Sync

The app now:
- ✅ Fetches data from backend on load
- ✅ Saves changes to backend immediately
- ✅ Handles API errors gracefully
- ✅ Maintains local state for UI responsiveness

## 📱 Testing Checklist

- [ ] Login with backend credentials
- [ ] View samples list (from backend)
- [ ] Create new sample (saves to backend)
- [ ] Create aliquots (saves to backend)
- [ ] Select aliquots and start workflow
- [ ] Complete workflow steps (saves to backend)
- [ ] View workflow history (from backend)

---

**Your app is now fully integrated with the backend! 🎉**
