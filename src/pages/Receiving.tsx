import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { DatabaseService } from '../services/database';
import { useAuthStore } from '../store/authStore';
import './Receiving.css';

export default function Receiving() {
  const { user } = useAuthStore();
  const [scannedOrderId, setScannedOrderId] = useState('');
  const [accessionId, setAccessionId] = useState('');

  const { data: orders } = useQuery('receiving-orders', () =>
    DatabaseService.getOrders({ status: 'received' })
  );

  const handleAccession = async () => {
    if (!scannedOrderId) {
      alert('Please scan or enter order ID');
      return;
    }

    try {
      const order = orders?.find((o: any) => o.order_number === scannedOrderId);
      if (!order) {
        alert('Order not found or not in received status');
        return;
      }

      // Generate accession ID
      const newAccessionId = await DatabaseService.generateAccessionId();

      // Create accession
      await DatabaseService.createAccession({
        accession_id: newAccessionId,
        order_id: order.id,
        received_by: user!.id,
        created_by: user!.id,
      });

      // Update order status
      await DatabaseService.updateOrderStatus(order.id, 'accessioned', user!.id);

      setAccessionId(newAccessionId);
      alert(`Accession created: ${newAccessionId}`);
      setScannedOrderId('');
    } catch (error: any) {
      alert('Error: ' + error.message);
    }
  };

  return (
    <div className="receiving-page">
      <div className="page-header">
        <h1>Receiving & Accessioning</h1>
      </div>

      <div className="receiving-grid">
        <div className="accession-panel">
          <h2>Accession Sample</h2>
          <div className="accession-form">
            <div className="form-group">
              <label>Scan Order ID / Barcode *</label>
              <input
                type="text"
                value={scannedOrderId}
                onChange={(e) => setScannedOrderId(e.target.value)}
                onKeyPress={(e) => e.key === 'Enter' && handleAccession()}
                placeholder="Scan or enter order ID"
                autoFocus
              />
            </div>

            {accessionId && (
              <div className="accession-result">
                <h3>Accession Created</h3>
                <div className="accession-id">{accessionId}</div>
                <button
                  onClick={() => navigator.clipboard.writeText(accessionId)}
                  className="btn-secondary"
                >
                  Copy Accession ID
                </button>
              </div>
            )}

            <button onClick={handleAccession} className="btn-primary">
              Create Accession
            </button>
          </div>
        </div>

        <div className="orders-panel">
          <h2>Received Orders</h2>
          <div className="orders-list">
            {orders?.map((order: any) => (
              <div key={order.id} className="order-item">
                <div className="order-header">
                  <strong>{order.order_number}</strong>
                  <span className="order-date">
                    {new Date(order.order_date).toLocaleDateString()}
                  </span>
                </div>
                <div className="order-patient">
                  {order.first_name} {order.last_name}
                </div>
                <div className="order-test">{order.test_type}</div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

