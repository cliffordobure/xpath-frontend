import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { DatabaseService } from '../services/database';
import { useAuthStore } from '../store/authStore';
import './Histology.css';

export default function Histology() {
  const { user } = useAuthStore();
  const [activeTab, setActiveTab] = useState<'grossing' | 'processing' | 'embedding' | 'sectioning' | 'staining'>('grossing');
  const [scannedId, setScannedId] = useState('');

  const { data: accessions } = useQuery('histology-accessions', async () => {
    if (!window.electronAPI) return [];
    return window.electronAPI.dbQuery(
      `SELECT a.*, o.order_number, o.test_type, p.first_name, p.last_name
       FROM accessions a
       JOIN orders o ON a.order_id = o.id
       JOIN patients p ON o.patient_id = p.id
       WHERE o.status IN ('accessioned', 'grossed', 'processing', 'embedded', 'sectioned', 'stained')
       ORDER BY a.received_date DESC
       LIMIT 50`
    );
  });

  const handleGrossing = async () => {
    // TODO: Implement grossing workflow
    alert('Grossing workflow - to be implemented');
  };

  const handleProcessing = async () => {
    // TODO: Implement processing workflow
    alert('Processing workflow - to be implemented');
  };

  const handleEmbedding = async () => {
    // TODO: Implement embedding workflow
    alert('Embedding workflow - to be implemented');
  };

  const handleSectioning = async () => {
    // TODO: Implement sectioning workflow
    alert('Sectioning workflow - to be implemented');
  };

  const handleStaining = async () => {
    // TODO: Implement staining workflow
    alert('Staining workflow - to be implemented');
  };

  return (
    <div className="histology-page">
      <div className="page-header">
        <h1>Histology Workflow</h1>
      </div>

      <div className="histology-tabs">
        <button
          className={activeTab === 'grossing' ? 'active' : ''}
          onClick={() => setActiveTab('grossing')}
        >
          Grossing
        </button>
        <button
          className={activeTab === 'processing' ? 'active' : ''}
          onClick={() => setActiveTab('processing')}
        >
          Processing
        </button>
        <button
          className={activeTab === 'embedding' ? 'active' : ''}
          onClick={() => setActiveTab('embedding')}
        >
          Embedding
        </button>
        <button
          className={activeTab === 'sectioning' ? 'active' : ''}
          onClick={() => setActiveTab('sectioning')}
        >
          Sectioning
        </button>
        <button
          className={activeTab === 'staining' ? 'active' : ''}
          onClick={() => setActiveTab('staining')}
        >
          Staining
        </button>
      </div>

      <div className="histology-content">
        <div className="workflow-panel">
          <h2>{activeTab.charAt(0).toUpperCase() + activeTab.slice(1)}</h2>
          <div className="scan-form">
            <div className="form-group">
              <label>Scan Accession ID / Barcode</label>
              <input
                type="text"
                value={scannedId}
                onChange={(e) => setScannedId(e.target.value)}
                placeholder="Scan or enter accession ID"
                autoFocus
              />
            </div>
            <button
              onClick={
                activeTab === 'grossing' ? handleGrossing :
                activeTab === 'processing' ? handleProcessing :
                activeTab === 'embedding' ? handleEmbedding :
                activeTab === 'sectioning' ? handleSectioning :
                handleStaining
              }
              className="btn-primary"
            >
              Process {activeTab.charAt(0).toUpperCase() + activeTab.slice(1)}
            </button>
          </div>
        </div>

        <div className="worklist-panel">
          <h2>Worklist</h2>
          <div className="worklist">
            {accessions?.map((accession: any) => (
              <div key={accession.id} className="worklist-item">
                <div className="item-header">
                  <strong>{accession.accession_id}</strong>
                  <span className="item-status">{accession.status}</span>
                </div>
                <div className="item-patient">
                  {accession.first_name} {accession.last_name}
                </div>
                <div className="item-test">{accession.test_type}</div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

