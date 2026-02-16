import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { DatabaseService } from '../services/database';
import { useAuthStore } from '../store/authStore';
import './Courier.css';

export default function Courier() {
  const { user } = useAuthStore();
  const [scannedOrderId, setScannedOrderId] = useState('');
  const [eventType, setEventType] = useState<'pickup' | 'delivery'>('pickup');
  const [location, setLocation] = useState('');

  const { data: orders } = useQuery('courier-orders', () =>
    DatabaseService.getOrders({ status: 'financially_cleared' })
  );

  const handleScan = async () => {
    if (!scannedOrderId) {
      alert('Please enter or scan order ID');
      return;
    }

    try {
      // Find order by order number
      const order = orders?.find((o: any) => o.order_number === scannedOrderId);
      if (!order) {
        alert('Order not found');
        return;
      }

      // Log chain of custody event
      await DatabaseService.createChainOfCustodyEvent({
        order_id: order.id,
        event_type: eventType,
        courier_id: user!.id,
        location: location || undefined,
        created_by: user!.id,
      });

      // Update order status
      if (eventType === 'pickup') {
        await DatabaseService.updateOrderStatus(order.id, 'sample_in_transit', user!.id);
      } else if (eventType === 'delivery') {
        await DatabaseService.updateOrderStatus(order.id, 'received', user!.id);
      }

      alert(`${eventType === 'pickup' ? 'Pickup' : 'Delivery'} recorded successfully`);
      setScannedOrderId('');
      setLocation('');
    } catch (error: any) {
      alert('Error: ' + error.message);
    }
  };

  return (
    <div className="courier-page">
      <div className="page-header">
        <h1>Courier & Chain of Custody</h1>
      </div>

      <div className="courier-grid">
        <div className="scan-panel">
          <h2>Scan Order</h2>
          <div className="scan-form">
            <div className="form-group">
              <label>Event Type *</label>
              <select
                value={eventType}
                onChange={(e) => setEventType(e.target.value as 'pickup' | 'delivery')}
              >
                <option value="pickup">Pickup</option>
                <option value="delivery">Delivery</option>
              </select>
            </div>

            <div className="form-group">
              <label>Order ID / Barcode *</label>
              <input
                type="text"
                value={scannedOrderId}
                onChange={(e) => setScannedOrderId(e.target.value)}
                onKeyPress={(e) => e.key === 'Enter' && handleScan()}
                placeholder="Scan or enter order ID"
                autoFocus
              />
              <small className="form-hint">
                Use barcode scanner or manually enter order number
              </small>
            </div>

            <div className="form-group">
              <label>Location (Optional)</label>
              <input
                type="text"
                value={location}
                onChange={(e) => setLocation(e.target.value)}
                placeholder="e.g., Clinic ABC, Lab Reception"
              />
            </div>

            <button onClick={handleScan} className="btn-primary">
              Record {eventType === 'pickup' ? 'Pickup' : 'Delivery'}
            </button>
          </div>
        </div>

        <div className="orders-panel">
          <h2>Available Orders</h2>
          <div className="orders-list">
            {orders?.map((order: any) => (
              <div key={order.id} className="order-item">
                <div className="order-header">
                  <strong>{order.order_number}</strong>
                  <span className="order-status">{order.status}</span>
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

