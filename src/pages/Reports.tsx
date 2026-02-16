import { useQuery } from '@tanstack/react-query';
import { DatabaseService } from '../services/database';
import './Reports.css';

export default function Reports() {
  const { data: reports } = useQuery('reports', async () => {
    if (!window.electronAPI) return [];
    return window.electronAPI.dbQuery(
      `SELECT r.*, o.order_number, a.accession_id, p.first_name, p.last_name, u.full_name as signed_by_name
       FROM reports r
       JOIN orders o ON r.order_id = o.id
       JOIN accessions a ON r.accession_id = a.id
       JOIN patients p ON o.patient_id = p.id
       LEFT JOIN users u ON r.signed_by = u.id
       ORDER BY r.signed_date DESC
       LIMIT 100`
    );
  });

  return (
    <div className="reports-page">
      <div className="page-header">
        <h1>Reports</h1>
      </div>

      <div className="reports-table-container">
        <table className="reports-table">
          <thead>
            <tr>
              <th>Accession ID</th>
              <th>Patient</th>
              <th>Diagnosis</th>
              <th>Signed By</th>
              <th>Signed Date</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {reports?.map((report: any) => (
              <tr key={report.id}>
                <td>{report.accession_id}</td>
                <td>
                  {report.first_name} {report.last_name}
                </td>
                <td className="diagnosis-cell">
                  {report.diagnosis || 'N/A'}
                </td>
                <td>{report.signed_by_name || 'N/A'}</td>
                <td>
                  {report.signed_date
                    ? new Date(report.signed_date).toLocaleDateString()
                    : 'N/A'}
                </td>
                <td>
                  <button className="btn-link">View</button>
                  <button className="btn-link">Export PDF</button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}

