import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { DatabaseService } from '../services/database';
import { useAuthStore } from '../store/authStore';
import './Financial.css';

export default function Financial() {
  const { user } = useAuthStore();
  const [selectedOrder, setSelectedOrder] = useState<number | null>(null);
  const [paymentMethod, setPaymentMethod] = useState('cash');
  const [amount, setAmount] = useState('');
  const [insuranceProvider, setInsuranceProvider] = useState('');
  const [insurancePolicy, setInsurancePolicy] = useState('');

  const { data: orders } = useQuery('financial-orders', () =>
    DatabaseService.getOrders({ status: 'financial_hold' })
  );

  const { data: financialSummary } = useQuery(
    ['financial-summary', selectedOrder],
    () => selectedOrder ? DatabaseService.getOrderFinancialSummary(selectedOrder) : null,
    { enabled: !!selectedOrder }
  );

  const handlePayment = async () => {
    if (!selectedOrder || !amount) {
      alert('Please select an order and enter amount');
      return;
    }

    try {
      await DatabaseService.createFinancialTransaction({
        order_id: selectedOrder,
        transaction_type: 'payment',
        payment_method: paymentMethod,
        amount: parseFloat(amount),
        insurance_provider: insuranceProvider || undefined,
        insurance_policy_number: insurancePolicy || undefined,
        created_by: user!.id,
      });

      // Check if order should be cleared
      const summary = await DatabaseService.getOrderFinancialSummary(selectedOrder);
      // TODO: Get order total cost and compare
      // For now, if payment > 0, clear the order
      if (summary.total_paid > 0) {
        await DatabaseService.updateOrderStatus(selectedOrder, 'financially_cleared', user!.id);
      }

      alert('Payment recorded successfully');
      setAmount('');
      setSelectedOrder(null);
    } catch (error: any) {
      alert('Error recording payment: ' + error.message);
    }
  };

  return (
    <div className="financial-page">
      <div className="page-header">
        <h1>Financial Control</h1>
      </div>

      <div className="financial-grid">
        <div className="orders-panel">
          <h2>Orders on Financial Hold</h2>
          <div className="orders-list">
            {orders?.map((order: any) => (
              <div
                key={order.id}
                className={`order-item ${selectedOrder === order.id ? 'selected' : ''}`}
                onClick={() => setSelectedOrder(order.id)}
              >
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

        <div className="payment-panel">
          <h2>Process Payment</h2>
          {selectedOrder ? (
            <div className="payment-form">
              {financialSummary && (
                <div className="financial-summary">
                  <div className="summary-item">
                    <span>Total Paid:</span>
                    <strong>KES {financialSummary.total_paid || 0}</strong>
                  </div>
                  <div className="summary-item">
                    <span>Transactions:</span>
                    <strong>{financialSummary.transaction_count || 0}</strong>
                  </div>
                </div>
              )}

              <div className="form-group">
                <label>Payment Method *</label>
                <select
                  value={paymentMethod}
                  onChange={(e) => setPaymentMethod(e.target.value)}
                >
                  <option value="cash">Cash</option>
                  <option value="m_pesa">M-Pesa</option>
                  <option value="card">Card</option>
                  <option value="insurance">Insurance</option>
                </select>
              </div>

              {paymentMethod === 'insurance' && (
                <>
                  <div className="form-group">
                    <label>Insurance Provider</label>
                    <input
                      type="text"
                      value={insuranceProvider}
                      onChange={(e) => setInsuranceProvider(e.target.value)}
                      placeholder="e.g., NHIF, AAR, etc."
                    />
                  </div>
                  <div className="form-group">
                    <label>Policy Number</label>
                    <input
                      type="text"
                      value={insurancePolicy}
                      onChange={(e) => setInsurancePolicy(e.target.value)}
                      placeholder="Enter policy number"
                    />
                  </div>
                </>
              )}

              <div className="form-group">
                <label>Amount (KES) *</label>
                <input
                  type="number"
                  value={amount}
                  onChange={(e) => setAmount(e.target.value)}
                  placeholder="0.00"
                  step="0.01"
                  min="0"
                />
              </div>

              <button onClick={handlePayment} className="btn-primary">
                Record Payment
              </button>
            </div>
          ) : (
            <div className="no-selection">
              <p>Select an order to process payment</p>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}

