import { useQuery } from '@tanstack/react-query';
import { DatabaseService } from '../services/database';
import { useAuthStore } from '../store/authStore';
import './Dashboard.css';

export default function Dashboard() {
  const { user } = useAuthStore();

  const { data: orders } = useQuery('dashboard-orders', () =>
    DatabaseService.getOrders()
  );

  const stats = {
    totalOrders: orders?.length || 0,
    pendingFinancial: orders?.filter((o: any) => o.status === 'financial_hold').length || 0,
    inProgress: orders?.filter((o: any) =>
      ['accessioned', 'grossed', 'processing', 'embedded', 'sectioned', 'stained'].includes(o.status)
    ).length || 0,
    underReview: orders?.filter((o: any) => o.status === 'under_review').length || 0,
  };

  return (
    <div className="dashboard">
      <div className="dashboard-header">
        <h1>Dashboard</h1>
        <p>Welcome back, {user?.full_name}</p>
      </div>

      <div className="stats-grid">
        <div className="stat-card">
          <div className="stat-icon">📋</div>
          <div className="stat-content">
            <div className="stat-value">{stats.totalOrders}</div>
            <div className="stat-label">Total Orders</div>
          </div>
        </div>

        <div className="stat-card">
          <div className="stat-icon">💰</div>
          <div className="stat-content">
            <div className="stat-value">{stats.pendingFinancial}</div>
            <div className="stat-label">Pending Financial</div>
          </div>
        </div>

        <div className="stat-card">
          <div className="stat-icon">🔬</div>
          <div className="stat-content">
            <div className="stat-value">{stats.inProgress}</div>
            <div className="stat-label">In Progress</div>
          </div>
        </div>

        <div className="stat-card">
          <div className="stat-icon">👨‍⚕️</div>
          <div className="stat-content">
            <div className="stat-value">{stats.underReview}</div>
            <div className="stat-label">Under Review</div>
          </div>
        </div>
      </div>

      <div className="dashboard-content">
        <div className="recent-orders">
          <h2>Recent Orders</h2>
          <div className="orders-table">
            <table>
              <thead>
                <tr>
                  <th>Order #</th>
                  <th>Patient</th>
                  <th>Test Type</th>
                  <th>Status</th>
                  <th>Date</th>
                </tr>
              </thead>
              <tbody>
                {orders?.slice(0, 10).map((order: any) => (
                  <tr key={order.id}>
                    <td>{order.order_number}</td>
                    <td>{order.first_name} {order.last_name}</td>
                    <td>{order.test_type}</td>
                    <td>
                      <span className={`status-badge status-${order.status}`}>
                        {order.status.replace('_', ' ')}
                      </span>
                    </td>
                    <td>{new Date(order.order_date).toLocaleDateString()}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      </div>
    </div>
  );
}

