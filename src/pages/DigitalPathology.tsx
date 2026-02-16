import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { DatabaseService } from '../services/database';
import { useAuthStore } from '../store/authStore';
import './DigitalPathology.css';

export default function DigitalPathology() {
  const { user } = useAuthStore();
  const [scannedSlideId, setScannedSlideId] = useState('');
  const [wsiPath, setWsiPath] = useState('');
  const [magnification, setMagnification] = useState('40');

  const { data: slides } = useQuery('digital-slides', async () => {
    if (!window.electronAPI) return [];
    return window.electronAPI.dbQuery(
      `SELECT s.*, b.block_id, sp.part_id, a.accession_id
       FROM slides s
       JOIN blocks b ON s.block_id = b.id
       JOIN specimen_parts sp ON b.specimen_part_id = sp.id
       JOIN accessions a ON sp.accession_id = a.id
       WHERE s.qc_status = 'passed'
       ORDER BY s.staining_date DESC
       LIMIT 50`
    );
  });

  const handleLinkWSI = async () => {
    if (!scannedSlideId || !wsiPath) {
      alert('Please enter slide ID and WSI path');
      return;
    }

    try {
      if (!window.electronAPI) throw new Error('Electron API not available');
      await window.electronAPI.dbExecute(
        `INSERT INTO wsis (slide_id, wsi_path, magnification, scan_date, scanned_by, created_by)
         VALUES (?, ?, ?, CURRENT_TIMESTAMP, ?, ?)`,
        [scannedSlideId, wsiPath, parseInt(magnification), user!.id, user!.id]
      );

      alert('WSI linked successfully');
      setScannedSlideId('');
      setWsiPath('');
    } catch (error: any) {
      alert('Error: ' + error.message);
    }
  };

  return (
    <div className="digital-pathology-page">
      <div className="page-header">
        <h1>Digital Pathology</h1>
      </div>

      <div className="digital-grid">
        <div className="wsi-panel">
          <h2>Link Whole Slide Image</h2>
          <div className="wsi-form">
            <div className="form-group">
              <label>Scan Slide ID / Barcode *</label>
              <input
                type="text"
                value={scannedSlideId}
                onChange={(e) => setScannedSlideId(e.target.value)}
                placeholder="Scan or enter slide ID"
                autoFocus
              />
            </div>

            <div className="form-group">
              <label>WSI Path / URL *</label>
              <input
                type="text"
                value={wsiPath}
                onChange={(e) => setWsiPath(e.target.value)}
                placeholder="Path to WSI file or URL"
              />
            </div>

            <div className="form-group">
              <label>Magnification</label>
              <select value={magnification} onChange={(e) => setMagnification(e.target.value)}>
                <option value="10">10x</option>
                <option value="20">20x</option>
                <option value="40">40x</option>
                <option value="60">60x</option>
              </select>
            </div>

            <button onClick={handleLinkWSI} className="btn-primary">
              Link WSI
            </button>
          </div>
        </div>

        <div className="slides-panel">
          <h2>Scanned Slides</h2>
          <div className="slides-list">
            {slides?.map((slide: any) => (
              <div key={slide.id} className="slide-item">
                <div className="slide-header">
                  <strong>{slide.slide_id}</strong>
                  <span className="slide-status">{slide.qc_status}</span>
                </div>
                <div className="slide-info">
                  <div>Accession: {slide.accession_id}</div>
                  <div>Block: {slide.block_id}</div>
                  <div>Staining: {slide.staining_type}</div>
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

