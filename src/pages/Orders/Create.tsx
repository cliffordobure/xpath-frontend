import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useForm } from 'react-hook-form';
import { DatabaseService } from '../../services/database';
import { useAuthStore } from '../../store/authStore';
import './Create.css';

interface OrderFormData {
  patient_id: string;
  test_type: string;
  clinical_notes: string;
  priority: string;
}

export default function OrderCreate() {
  const navigate = useNavigate();
  const { user } = useAuthStore();
  const [searchTerm, setSearchTerm] = useState('');
  const [searchResults, setSearchResults] = useState<any[]>([]);
  const [selectedPatient, setSelectedPatient] = useState<any>(null);
  const [loading, setLoading] = useState(false);
  const [ocrImage, setOcrImage] = useState<string | null>(null);

  const {
    register,
    handleSubmit,
    formState: { errors },
  } = useForm<OrderFormData>();

  const handleSearch = async () => {
    if (searchTerm.length < 2) return;
    const results = await DatabaseService.searchPatients(searchTerm);
    setSearchResults(results);
  };

  const handleImageUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (file) {
      const reader = new FileReader();
      reader.onload = (event) => {
        const imageData = event.target?.result as string;
        setOcrImage(imageData);
        // TODO: Implement OCR extraction
        // For now, just show the image
      };
      reader.readAsDataURL(file);
    }
  };

  const onSubmit = async (data: OrderFormData) => {
    if (!selectedPatient) {
      alert('Please select a patient');
      return;
    }

    setLoading(true);
    try {
      // Generate order number
      const orderNumber = `ORD-${Date.now()}`;

      await DatabaseService.createOrder({
        order_number: orderNumber,
        patient_id: selectedPatient.id,
        clinician_id: user!.id,
        test_type: data.test_type,
        clinical_notes: data.clinical_notes,
        priority: data.priority,
        created_by: user!.id,
      });

      navigate('/orders');
    } catch (error: any) {
      alert('Error creating order: ' + error.message);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="order-create-page">
      <div className="page-header">
        <h1>Create New Order</h1>
        <button onClick={() => navigate('/orders')} className="btn-secondary">
          Cancel
        </button>
      </div>

      <form onSubmit={handleSubmit(onSubmit)} className="order-form">
        <div className="form-section">
          <h2>Patient Selection</h2>
          <div className="patient-search">
            <input
              type="text"
              placeholder="Search by name, ID, or phone..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              onKeyUp={handleSearch}
              className="search-input"
            />
            <button type="button" onClick={handleSearch} className="btn-search">
              Search
            </button>
          </div>

          {searchResults.length > 0 && (
            <div className="search-results">
              {searchResults.map((patient) => (
                <div
                  key={patient.id}
                  className={`patient-card ${selectedPatient?.id === patient.id ? 'selected' : ''}`}
                  onClick={() => setSelectedPatient(patient)}
                >
                  <div className="patient-info">
                    <strong>{patient.first_name} {patient.last_name}</strong>
                    <div className="patient-details">
                      ID: {patient.patient_id} | {patient.phone || 'No phone'}
                    </div>
                  </div>
                </div>
              ))}
            </div>
          )}

          {selectedPatient && (
            <div className="selected-patient">
              <strong>Selected:</strong> {selectedPatient.first_name} {selectedPatient.last_name}
            </div>
          )}
        </div>

        <div className="form-section">
          <h2>Order Information</h2>
          <div className="form-row">
            <div className="form-group">
              <label>Test Type *</label>
              <input
                {...register('test_type', { required: 'Test type is required' })}
                placeholder="e.g., Histopathology, IHC, etc."
              />
              {errors.test_type && <span className="error">{errors.test_type.message}</span>}
            </div>

            <div className="form-group">
              <label>Priority *</label>
              <select {...register('priority', { required: true })}>
                <option value="routine">Routine</option>
                <option value="urgent">Urgent</option>
                <option value="stat">STAT</option>
              </select>
            </div>
          </div>

          <div className="form-group">
            <label>Clinical Notes</label>
            <textarea
              {...register('clinical_notes')}
              rows={4}
              placeholder="Enter clinical information, history, etc."
            />
          </div>
        </div>

        <div className="form-section">
          <h2>OCR Upload (Optional)</h2>
          <div className="ocr-upload">
            <input
              type="file"
              accept="image/*"
              onChange={handleImageUpload}
              className="file-input"
            />
            {ocrImage && (
              <div className="ocr-preview">
                <img src={ocrImage} alt="Uploaded" />
                <p className="ocr-note">OCR extraction will be implemented with backend integration</p>
              </div>
            )}
          </div>
        </div>

        <div className="form-actions">
          <button type="submit" className="btn-primary" disabled={loading || !selectedPatient}>
            {loading ? 'Creating...' : 'Create Order'}
          </button>
        </div>
      </form>
    </div>
  );
}

