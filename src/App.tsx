import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import Layout from './components/Layout';
import Login from './pages/Login';
import Dashboard from './pages/Dashboard';
import Orders from './pages/Orders';
import OrderCreate from './pages/Orders/Create';
import Financial from './pages/Financial';
import Courier from './pages/Courier';
import Receiving from './pages/Receiving';
import Histology from './pages/Histology';
import DigitalPathology from './pages/DigitalPathology';
import PathologistReview from './pages/PathologistReview';
import Reports from './pages/Reports';
import Archiving from './pages/Archiving';
import { useAuthStore } from './store/authStore';

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      refetchOnWindowFocus: false,
      retry: 1,
    },
  },
});

function PrivateRoute({ children }: { children: React.ReactNode }) {
  const { isAuthenticated } = useAuthStore();
  return isAuthenticated ? <>{children}</> : <Navigate to="/login" />;
}

function App() {
  return (
    <QueryClientProvider client={queryClient}>
      <BrowserRouter>
        <Routes>
          <Route path="/login" element={<Login />} />
          <Route
            path="/"
            element={
              <PrivateRoute>
                <Layout />
              </PrivateRoute>
            }
          >
            <Route index element={<Dashboard />} />
            <Route path="orders" element={<Orders />} />
            <Route path="orders/create" element={<OrderCreate />} />
            <Route path="financial" element={<Financial />} />
            <Route path="courier" element={<Courier />} />
            <Route path="receiving" element={<Receiving />} />
            <Route path="histology" element={<Histology />} />
            <Route path="digital-pathology" element={<DigitalPathology />} />
            <Route path="pathologist-review" element={<PathologistReview />} />
            <Route path="reports" element={<Reports />} />
            <Route path="archiving" element={<Archiving />} />
          </Route>
        </Routes>
      </BrowserRouter>
    </QueryClientProvider>
  );
}

export default App;

