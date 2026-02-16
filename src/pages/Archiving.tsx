import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { DatabaseService } from '../services/database';
import { useAuthStore } from '../store/authStore';
import './Archiving.css';

export default function Archiving() {
  const { user } = useAuthStore();
  const [scannedId, setScannedId] = useState('');
  const [boxNumber, setBoxNumber] = useState('');
  const [cabinetNumber, setCabinetNumber] = useState('');
  const [roomNumber, setRoomNumber] = useState('');

  const { data: archivedItems } = useQuery('archived-items', async () => {
    if (!window.electronAPI) return [];
    return window.electronAPI.dbQuery(
      `SELECT al.*, s.slide_id, b.block_id
       FROM archive_locations al
       LEFT JOIN slides s ON al.slide_id = s.id
       LEFT JOIN blocks b ON al.block_id = b.id
       ORDER BY al.archived_date DESC
       LIMIT 100`
    );
  });

  const handleArchive = async () => {
    if (!scannedId || !boxNumber) {
      alert('Please enter item ID and box number');
      return;
    }

    try {
      if (!window.electronAPI) throw new Error('Electron API not available');
      // Determine if it's a slide or block
      const slide = await window.electronAPI.dbQuery(
        'SELECT id FROM slides WHERE slide_id = ?',
        [scannedId]
      );
      const block = await window.electronAPI.dbQuery(
        'SELECT id FROM blocks WHERE block_id = ?',
        [scannedId]
      );

      if (slide.length > 0) {
        await window.electronAPI.dbExecute(
          `INSERT INTO archive_locations 
           (slide_id, box_number, cabinet_number, room_number, archived_by)
           VALUES (?, ?, ?, ?, ?)`,
          [slide[0].id, boxNumber, cabinetNumber || null, roomNumber || null, user!.id]
        );
      } else if (block.length > 0) {
        await window.electronAPI.dbExecute(
          `INSERT INTO archive_locations 
           (block_id, box_number, cabinet_number, room_number, archived_by)
           VALUES (?, ?, ?, ?, ?)`,
          [block[0].id, boxNumber, cabinetNumber || null, roomNumber || null, user!.id]
        );
      } else {
        alert('Item not found');
        return;
      }

      alert('Item archived successfully');
      setScannedId('');
      setBoxNumber('');
      setCabinetNumber('');
      setRoomNumber('');
    } catch (error: any) {
      alert('Error: ' + error.message);
    }
  };

  return (
    <div className="archiving-page">
      <div className="page-header">
        <h1>Archiving & Disposal</h1>
      </div>

      <div className="archiving-grid">
        <div className="archive-panel">
          <h2>Archive Item</h2>
          <div className="archive-form">
            <div className="form-group">
              <label>Scan Slide/Block ID *</label>
              <input
                type="text"
                value={scannedId}
                onChange={(e) => setScannedId(e.target.value)}
                placeholder="Scan or enter slide/block ID"
                autoFocus
              />
            </div>

            <div className="form-group">
              <label>Box Number *</label>
              <input
                type="text"
                value={boxNumber}
                onChange={(e) => setBoxNumber(e.target.value)}
                placeholder="Enter box number"
              />
            </div>

            <div className="form-group">
              <label>Cabinet Number</label>
              <input
                type="text"
                value={cabinetNumber}
                onChange={(e) => setCabinetNumber(e.target.value)}
                placeholder="Enter cabinet number"
              />
            </div>

            <div className="form-group">
              <label>Room Number</label>
              <input
                type="text"
                value={roomNumber}
                onChange={(e) => setRoomNumber(e.target.value)}
                placeholder="Enter room number"
              />
            </div>

            <button onClick={handleArchive} className="btn-primary">
              Archive Item
            </button>
          </div>
        </div>

        <div className="archive-list-panel">
          <h2>Archived Items</h2>
          <div className="archive-list">
            {archivedItems?.map((item: any) => (
              <div key={item.id} className="archive-item">
                <div className="item-header">
                  <strong>{item.slide_id || item.block_id}</strong>
                  <span className="item-date">
                    {new Date(item.archived_date).toLocaleDateString()}
                  </span>
                </div>
                <div className="item-location">
                  Box: {item.box_number}
                  {item.cabinet_number && ` | Cabinet: ${item.cabinet_number}`}
                  {item.room_number && ` | Room: ${item.room_number}`}
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

