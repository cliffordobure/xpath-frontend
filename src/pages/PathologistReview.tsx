import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { DatabaseService } from '../services/database';
import { useAuthStore } from '../store/authStore';
import './PathologistReview.css';

export default function PathologistReview() {
  const { user } = useAuthStore();
  const [selectedCase, setSelectedCase] = useState<any>(null);
  const [diagnosis, setDiagnosis] = useState('');
  const [microscopicDescription, setMicroscopicDescription] = useState('');
  const [clinicianCallLog, setClinicianCallLog] = useState('');

  const { data: cases } = useQuery('review-cases', async () => {
    if (!window.electronAPI) return [];
    return window.electronAPI.dbQuery(
      `SELECT a.*, o.id as order_id, o.order_number, o.test_type, p.first_name, p.last_name, p.patient_id as patient_identifier
       FROM accessions a
       JOIN orders o ON a.order_id = o.id
       JOIN patients p ON o.patient_id = p.id
       WHERE o.status = 'under_review'
       ORDER BY a.received_date DESC
       LIMIT 50`
    );
  });

  const handleSignOut = async () => {
    if (!selectedCase || !diagnosis) {
      alert('Please select a case and enter diagnosis');
      return;
    }

    try {
      if (!window.electronAPI) throw new Error('Electron API not available');
      // Create report
      await window.electronAPI.dbExecute(
        `INSERT INTO reports 
         (order_id, accession_id, diagnosis, microscopic_description, clinician_call_log, signed_by, signed_date, created_by)
         VALUES (?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP, ?)`,
        [
          selectedCase.order_id,
          selectedCase.id,
          diagnosis,
          microscopicDescription || null,
          clinicianCallLog || null,
          user!.id,
          user!.id,
        ]
      );

      // Update order status
      await DatabaseService.updateOrderStatus(selectedCase.order_id, 'reported', user!.id);

      alert('Report signed out successfully');
      setSelectedCase(null);
      setDiagnosis('');
      setMicroscopicDescription('');
      setClinicianCallLog('');
    } catch (error: any) {
      alert('Error: ' + error.message);
    }
  };

  return (
    <div className="pathologist-review-page">
      <div className="page-header">
        <h1>Pathologist Review</h1>
      </div>

      <div className="review-grid">
        <div className="cases-panel">
          <h2>Cases Under Review</h2>
          <div className="cases-list">
            {cases?.map((caseItem: any) => (
              <div
                key={caseItem.id}
                className={`case-item ${selectedCase?.id === caseItem.id ? 'selected' : ''}`}
                onClick={() => setSelectedCase(caseItem)}
              >
                <div className="case-header">
                  <strong>{caseItem.accession_id}</strong>
                  <span className="case-date">
                    {new Date(caseItem.received_date).toLocaleDateString()}
                  </span>
                </div>
                <div className="case-patient">
                  {caseItem.first_name} {caseItem.last_name}
                </div>
                <div className="case-test">{caseItem.test_type}</div>
              </div>
            ))}
          </div>
        </div>

        <div className="report-panel">
          <h2>Report Editor</h2>
          {selectedCase ? (
            <div className="report-form">
              <div className="case-info">
                <h3>Case Information</h3>
                <div className="info-row">
                  <span>Accession:</span>
                  <strong>{selectedCase.accession_id}</strong>
                </div>
                <div className="info-row">
                  <span>Patient:</span>
                  <strong>{selectedCase.first_name} {selectedCase.last_name}</strong>
                </div>
                <div className="info-row">
                  <span>Test Type:</span>
                  <strong>{selectedCase.test_type}</strong>
                </div>
              </div>

              <div className="form-group">
                <label>Diagnosis *</label>
                <textarea
                  value={diagnosis}
                  onChange={(e) => setDiagnosis(e.target.value)}
                  rows={4}
                  placeholder="Enter diagnosis..."
                  required
                />
              </div>

              <div className="form-group">
                <label>Microscopic Description</label>
                <textarea
                  value={microscopicDescription}
                  onChange={(e) => setMicroscopicDescription(e.target.value)}
                  rows={6}
                  placeholder="Enter microscopic description..."
                />
              </div>

              <div className="form-group">
                <label>Clinician Call Log (Mandatory)</label>
                <textarea
                  value={clinicianCallLog}
                  onChange={(e) => setClinicianCallLog(e.target.value)}
                  rows={3}
                  placeholder="Record any communication with clinician..."
                  required
                />
              </div>

              <div className="form-actions">
                <button onClick={handleSignOut} className="btn-primary">
                  Sign Out Report
                </button>
              </div>
            </div>
          ) : (
            <div className="no-selection">
              <p>Select a case to review</p>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}

