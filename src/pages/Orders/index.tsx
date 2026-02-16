import { useQuery } from '@tanstack/react-query';
import { Link } from 'react-router-dom';
import { DatabaseService } from '../../services/database';
import './Orders.css';

export default function Orders() {
  const { data: orders, refetch } = useQuery('orders', () =>
    DatabaseService.getOrders()
  );

  return (
    <div className="orders-page">
      <div className="page-header">
        <h1>Orders</h1>
        <Link to="/orders/create" className="btn-primary">
          + Create New Order
        </Link>
      </div>

      <div className="orders-filters">
        <select className="filter-select">
          <option value="">All Statuses</option>
          <option value="order_created">Order Created</option>
          <option value="financial_hold">Financial Hold</option>
          <option value="financially_cleared">Financially Cleared</option>
          <option value="under_review">Under Review</option>
          <option value="reported">Reported</option>
        </select>
      </div>

      <div className="orders-table-container">
        <table className="orders-table">
          <thead>
            <tr>
              <th>Order #</th>
              <th>Patient</th>
              <th>Test Type</th>
              <th>Priority</th>
              <th>Status</th>
              <th>Order Date</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {orders?.map((order: any) => (
              <tr key={order.id}>
                <td>{order.order_number}</td>
                <td>
                  {order.first_name} {order.last_name}
                  <br />
                  <small className="text-muted">{order.patient_identifier}</small>
                </td>
                <td>{order.test_type}</td>
                <td>
                  <span className={`priority-badge priority-${order.priority}`}>
                    {order.priority}
                  </span>
                </td>
                <td>
                  <span className={`status-badge status-${order.status}`}>
                    {order.status.replace(/_/g, ' ')}
                  </span>
                </td>
                <td>{new Date(order.order_date).toLocaleDateString()}</td>
                <td>
                  <Link to={`/orders/${order.id}`} className="btn-link">
                    View
                  </Link>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}

