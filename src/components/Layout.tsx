import { Outlet, Link, useLocation, useNavigate } from 'react-router-dom';
import { useAuthStore } from '../store/authStore';
import './Layout.css';

export default function Layout() {
  const location = useLocation();
  const navigate = useNavigate();
  const { user, logout } = useAuthStore();

  const menuItems = [
    { path: '/', label: 'Dashboard', icon: '📊' },
    { path: '/orders', label: 'Orders', icon: '📋' },
    { path: '/financial', label: 'Financial', icon: '💰' },
    { path: '/courier', label: 'Courier', icon: '🚚' },
    { path: '/receiving', label: 'Receiving', icon: '📦' },
    { path: '/histology', label: 'Histology', icon: '🔬' },
    { path: '/digital-pathology', label: 'Digital Pathology', icon: '🖼️' },
    { path: '/pathologist-review', label: 'Pathologist Review', icon: '👨‍⚕️' },
    { path: '/reports', label: 'Reports', icon: '📄' },
    { path: '/archiving', label: 'Archiving', icon: '📁' },
  ];

  const handleLogout = () => {
    logout();
    navigate('/login');
  };

  return (
    <div className="layout">
      <aside className="sidebar">
        <div className="sidebar-header">
          <h1>X-PATH</h1>
          <p className="subtitle">Histopathology LIMS</p>
        </div>
        <nav className="sidebar-nav">
          {menuItems.map((item) => (
            <Link
              key={item.path}
              to={item.path}
              className={`nav-item ${location.pathname === item.path ? 'active' : ''}`}
            >
              <span className="nav-icon">{item.icon}</span>
              <span className="nav-label">{item.label}</span>
            </Link>
          ))}
        </nav>
        <div className="sidebar-footer">
          <div className="user-info">
            <div className="user-avatar">{user?.full_name.charAt(0).toUpperCase()}</div>
            <div className="user-details">
              <div className="user-name">{user?.full_name}</div>
              <div className="user-role">{user?.role}</div>
            </div>
          </div>
          <button onClick={handleLogout} className="logout-btn">
            Logout
          </button>
        </div>
      </aside>
      <main className="main-content">
        <Outlet />
      </main>
    </div>
  );
}

