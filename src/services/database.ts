// Database service layer - wraps Electron IPC calls

export class DatabaseService {
  private static async query(sql: string, params?: any[]): Promise<any> {
    if (!window.electronAPI) {
      throw new Error('Electron API not available');
    }
    return window.electronAPI.dbQuery(sql, params);
  }

  private static async execute(sql: string, params?: any[]): Promise<any> {
    if (!window.electronAPI) {
      throw new Error('Electron API not available');
    }
    return window.electronAPI.dbExecute(sql, params);
  }

  // Patient operations
  static async createPatient(data: {
    patient_id: string;
    first_name: string;
    last_name: string;
    date_of_birth?: string;
    gender?: string;
    phone?: string;
    email?: string;
    address?: string;
    created_by: number;
  }) {
    const result = await this.execute(
      `INSERT INTO patients (patient_id, first_name, last_name, date_of_birth, gender, phone, email, address, created_by)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        data.patient_id,
        data.first_name,
        data.last_name,
        data.date_of_birth || null,
        data.gender || null,
        data.phone || null,
        data.email || null,
        data.address || null,
        data.created_by,
      ]
    );
    return result.lastInsertRowid;
  }

  static async getPatient(id: number) {
    const results = await this.query('SELECT * FROM patients WHERE id = ?', [id]);
    return results[0] || null;
  }

  static async searchPatients(searchTerm: string) {
    return this.query(
      `SELECT * FROM patients 
       WHERE patient_id LIKE ? OR first_name LIKE ? OR last_name LIKE ? OR phone LIKE ?
       ORDER BY last_name, first_name
       LIMIT 50`,
      [`%${searchTerm}%`, `%${searchTerm}%`, `%${searchTerm}%`, `%${searchTerm}%`]
    );
  }

  // Order operations
  static async createOrder(data: {
    order_number: string;
    patient_id: number;
    clinician_id: number;
    test_type: string;
    clinical_notes?: string;
    priority?: string;
    created_by: number;
  }) {
    const result = await this.execute(
      `INSERT INTO orders (order_number, patient_id, clinician_id, test_type, clinical_notes, priority, status, created_by)
       VALUES (?, ?, ?, ?, ?, ?, 'order_created', ?)`,
      [
        data.order_number,
        data.patient_id,
        data.clinician_id,
        data.test_type,
        data.clinical_notes || null,
        data.priority || 'routine',
        data.created_by,
      ]
    );

    // Log workflow event
    await this.logWorkflowEvent({
      order_id: result.lastInsertRowid,
      event_type: 'order_created',
      from_status: null,
      to_status: 'order_created',
      user_id: data.created_by,
    });

    return result.lastInsertRowid;
  }

  static async getOrder(id: number) {
    const results = await this.query(
      `SELECT o.*, p.first_name, p.last_name, p.patient_id as patient_identifier
       FROM orders o
       JOIN patients p ON o.patient_id = p.id
       WHERE o.id = ?`,
      [id]
    );
    return results[0] || null;
  }

  static async getOrders(filters?: { status?: string; patient_id?: number }) {
    let sql = `SELECT o.*, p.first_name, p.last_name, p.patient_id as patient_identifier
               FROM orders o
               JOIN patients p ON o.patient_id = p.id
               WHERE 1=1`;
    const params: any[] = [];

    if (filters?.status) {
      sql += ' AND o.status = ?';
      params.push(filters.status);
    }

    if (filters?.patient_id) {
      sql += ' AND o.patient_id = ?';
      params.push(filters.patient_id);
    }

    sql += ' ORDER BY o.order_date DESC LIMIT 100';

    return this.query(sql, params);
  }

  static async updateOrderStatus(
    orderId: number,
    newStatus: string,
    userId: number
  ) {
    const order = await this.getOrder(orderId);
    if (!order) {
      throw new Error('Order not found');
    }

    const result = await this.execute(
      'UPDATE orders SET status = ?, updated_at = CURRENT_TIMESTAMP WHERE id = ?',
      [newStatus, orderId]
    );

    // Log workflow event
    await this.logWorkflowEvent({
      order_id: orderId,
      event_type: 'status_change',
      from_status: order.status,
      to_status: newStatus,
      user_id: userId,
    });

    return result;
  }

  // Financial operations
  static async createFinancialTransaction(data: {
    order_id: number;
    transaction_type: string;
    payment_method?: string;
    amount: number;
    currency?: string;
    insurance_provider?: string;
    insurance_policy_number?: string;
    created_by: number;
  }) {
    return this.execute(
      `INSERT INTO financial_transactions 
       (order_id, transaction_type, payment_method, amount, currency, insurance_provider, insurance_policy_number, created_by)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        data.order_id,
        data.transaction_type,
        data.payment_method || null,
        data.amount,
        data.currency || 'KES',
        data.insurance_provider || null,
        data.insurance_policy_number || null,
        data.created_by,
      ]
    );
  }

  static async getOrderFinancialSummary(orderId: number) {
    const results = await this.query(
      `SELECT 
        SUM(CASE WHEN transaction_type = 'payment' THEN amount ELSE 0 END) as total_paid,
        SUM(CASE WHEN transaction_type = 'refund' THEN amount ELSE 0 END) as total_refunded,
        COUNT(*) as transaction_count
       FROM financial_transactions
       WHERE order_id = ?`,
      [orderId]
    );
    return results[0] || { total_paid: 0, total_refunded: 0, transaction_count: 0 };
  }

  // Accession operations
  static async createAccession(data: {
    accession_id: string;
    order_id: number;
    received_date?: string;
    received_by: number;
    created_by: number;
  }) {
    return this.execute(
      `INSERT INTO accessions (accession_id, order_id, received_date, received_by, created_by)
       VALUES (?, ?, ?, ?, ?)`,
      [
        data.accession_id,
        data.order_id,
        data.received_date || new Date().toISOString(),
        data.received_by,
        data.created_by,
      ]
    );
  }

  static async generateAccessionId(): Promise<string> {
    const year = new Date().getFullYear().toString().slice(-2);
    const results = await this.query(
      `SELECT COUNT(*) as count FROM accessions WHERE accession_id LIKE ?`,
      [`XP-${year}-%`]
    );
    const count = (results[0]?.count || 0) + 1;
    return `XP-${year}-${count.toString().padStart(6, '0')}`;
  }

  // Workflow event logging
  static async logWorkflowEvent(data: {
    order_id?: number;
    accession_id?: number;
    event_type: string;
    from_status?: string | null;
    to_status?: string | null;
    event_data?: any;
    user_id: number;
    ip_address?: string;
    device_info?: string;
  }) {
    return this.execute(
      `INSERT INTO workflow_events 
       (order_id, accession_id, event_type, from_status, to_status, event_data, user_id, ip_address, device_info)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        data.order_id || null,
        data.accession_id || null,
        data.event_type,
        data.from_status || null,
        data.to_status || null,
        data.event_data ? JSON.stringify(data.event_data) : null,
        data.user_id,
        data.ip_address || null,
        data.device_info || null,
      ]
    );
  }

  // Get workflow history
  static async getWorkflowHistory(orderId: number) {
    return this.query(
      `SELECT we.*, u.full_name, u.role
       FROM workflow_events we
       LEFT JOIN users u ON we.user_id = u.id
       WHERE we.order_id = ?
       ORDER BY we.timestamp DESC`,
      [orderId]
    );
  }

  // Chain of custody operations
  static async createChainOfCustodyEvent(data: {
    order_id: number;
    event_type: string;
    courier_id: number;
    location?: string;
    created_by: number;
  }) {
    return this.execute(
      `INSERT INTO chain_of_custody 
       (order_id, event_type, courier_id, location, timestamp, created_by)
       VALUES (?, ?, ?, ?, CURRENT_TIMESTAMP, ?)`,
      [data.order_id, data.event_type, data.courier_id, data.location || null, data.created_by]
    );
  }

}

