import 'package:sqflite/sqflite.dart';

Future<void> createSchema(Database db) async {
  // Users & Roles
  await db.execute('''
    CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      username TEXT UNIQUE NOT NULL,
      email TEXT UNIQUE NOT NULL,
      password_hash TEXT NOT NULL,
      role TEXT NOT NULL CHECK(role IN ('clinician', 'courier', 'receiving_tech', 'histology_tech', 'pathologist', 'admin', 'archivist')),
      full_name TEXT NOT NULL,
      is_active INTEGER DEFAULT 1,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('''
    CREATE TABLE IF NOT EXISTS roles (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT UNIQUE NOT NULL,
      permissions TEXT NOT NULL,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP
    )
  ''');

  // Patients
  await db.execute('''
    CREATE TABLE IF NOT EXISTS patients (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      patient_id TEXT UNIQUE NOT NULL,
      first_name TEXT NOT NULL,
      last_name TEXT NOT NULL,
      date_of_birth DATE,
      gender TEXT CHECK(gender IN ('M', 'F', 'Other')),
      phone TEXT,
      email TEXT,
      address TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  // Orders
  await db.execute('''
    CREATE TABLE IF NOT EXISTS orders (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      order_number TEXT UNIQUE NOT NULL,
      patient_id INTEGER NOT NULL,
      clinician_id INTEGER NOT NULL,
      test_type TEXT NOT NULL,
      clinical_notes TEXT,
      priority TEXT DEFAULT 'routine' CHECK(priority IN ('routine', 'urgent', 'stat')),
      status TEXT DEFAULT 'order_created' CHECK(status IN (
        'order_created', 'financial_hold', 'financially_cleared', 'sample_in_transit',
        'received', 'accessioned', 'grossed', 'processing', 'embedded', 'sectioned',
        'stained', 'scanned', 'under_review', 'reported', 'released', 'archived', 'disposed'
      )),
      order_date DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (patient_id) REFERENCES patients(id),
      FOREIGN KEY (clinician_id) REFERENCES users(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_orders_patient ON orders(patient_id)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_orders_status ON orders(status)');

  // Financial Transactions
  await db.execute('''
    CREATE TABLE IF NOT EXISTS financial_transactions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      order_id INTEGER NOT NULL,
      transaction_type TEXT NOT NULL CHECK(transaction_type IN ('payment', 'refund', 'adjustment')),
      payment_method TEXT CHECK(payment_method IN ('cash', 'm_pesa', 'card', 'insurance', 'other')),
      amount REAL NOT NULL,
      currency TEXT DEFAULT 'KES',
      insurance_provider TEXT,
      insurance_policy_number TEXT,
      transaction_date DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      FOREIGN KEY (order_id) REFERENCES orders(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_financial_order ON financial_transactions(order_id)');

  // Accessions (Cases)
  await db.execute('''
    CREATE TABLE IF NOT EXISTS accessions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      accession_id TEXT UNIQUE NOT NULL,
      order_id INTEGER NOT NULL,
      received_date DATETIME,
      received_by INTEGER,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (order_id) REFERENCES orders(id),
      FOREIGN KEY (received_by) REFERENCES users(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_accessions_order ON accessions(order_id)');

  // Specimen Parts
  await db.execute('''
    CREATE TABLE IF NOT EXISTS specimen_parts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      part_id TEXT UNIQUE NOT NULL,
      accession_id INTEGER NOT NULL,
      part_label TEXT NOT NULL,
      description TEXT,
      container_type TEXT,
      fixative TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      FOREIGN KEY (accession_id) REFERENCES accessions(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_specimen_parts_accession ON specimen_parts(accession_id)');

  // Blocks
  await db.execute('''
    CREATE TABLE IF NOT EXISTS blocks (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      block_id TEXT UNIQUE NOT NULL,
      specimen_part_id INTEGER NOT NULL,
      block_number INTEGER NOT NULL,
      embedding_date DATETIME,
      embedded_by INTEGER,
      embedding_medium TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      FOREIGN KEY (specimen_part_id) REFERENCES specimen_parts(id),
      FOREIGN KEY (embedded_by) REFERENCES users(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_blocks_specimen_part ON blocks(specimen_part_id)');

  // Slides
  await db.execute('''
    CREATE TABLE IF NOT EXISTS slides (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      slide_id TEXT UNIQUE NOT NULL,
      block_id INTEGER NOT NULL,
      slide_number INTEGER NOT NULL,
      sectioning_date DATETIME,
      sectioned_by INTEGER,
      microtome_id TEXT,
      thickness_um INTEGER,
      staining_type TEXT,
      staining_date DATETIME,
      stained_by INTEGER,
      qc_status TEXT DEFAULT 'pending' CHECK(qc_status IN ('pending', 'passed', 'failed', 'rejected')),
      qc_notes TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      FOREIGN KEY (block_id) REFERENCES blocks(id),
      FOREIGN KEY (sectioned_by) REFERENCES users(id),
      FOREIGN KEY (stained_by) REFERENCES users(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_slides_block ON slides(block_id)');

  // Whole Slide Images (WSI)
  await db.execute('''
    CREATE TABLE IF NOT EXISTS wsis (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      slide_id INTEGER NOT NULL,
      wsi_path TEXT,
      wsi_url TEXT,
      scanner_id TEXT,
      magnification INTEGER,
      focus_score REAL,
      qc_flags TEXT,
      scan_date DATETIME,
      scanned_by INTEGER,
      metadata TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      FOREIGN KEY (slide_id) REFERENCES slides(id),
      FOREIGN KEY (scanned_by) REFERENCES users(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_wsis_slide ON wsis(slide_id)');

  // Workflow Events (Audit Log)
  await db.execute('''
    CREATE TABLE IF NOT EXISTS workflow_events (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      order_id INTEGER,
      accession_id INTEGER,
      event_type TEXT NOT NULL,
      from_status TEXT,
      to_status TEXT,
      event_data TEXT,
      user_id INTEGER NOT NULL,
      timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
      ip_address TEXT,
      device_info TEXT,
      FOREIGN KEY (order_id) REFERENCES orders(id),
      FOREIGN KEY (accession_id) REFERENCES accessions(id),
      FOREIGN KEY (user_id) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_workflow_events_order ON workflow_events(order_id)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_workflow_events_timestamp ON workflow_events(timestamp)');

  // Instruments
  await db.execute('''
    CREATE TABLE IF NOT EXISTS instruments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      instrument_id TEXT UNIQUE NOT NULL,
      instrument_type TEXT NOT NULL CHECK(instrument_type IN ('processor', 'embedder', 'microtome', 'stainer', 'scanner', 'other')),
      name TEXT NOT NULL,
      manufacturer TEXT,
      model TEXT,
      serial_number TEXT,
      calibration_date DATE,
      next_calibration_date DATE,
      is_active INTEGER DEFAULT 1,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  // QC Logs
  await db.execute('''
    CREATE TABLE IF NOT EXISTS qc_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      slide_id INTEGER,
      block_id INTEGER,
      qc_type TEXT NOT NULL CHECK(qc_type IN ('staining', 'sectioning', 'scanning', 'processing', 'other')),
      qc_status TEXT NOT NULL CHECK(qc_status IN ('passed', 'failed', 'rejected')),
      qc_notes TEXT,
      reagent_lot TEXT,
      reagent_expiry DATE,
      performed_by INTEGER NOT NULL,
      performed_date DATETIME DEFAULT CURRENT_TIMESTAMP,
      reviewed_by INTEGER,
      reviewed_date DATETIME,
      FOREIGN KEY (slide_id) REFERENCES slides(id),
      FOREIGN KEY (block_id) REFERENCES blocks(id),
      FOREIGN KEY (performed_by) REFERENCES users(id),
      FOREIGN KEY (reviewed_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_qc_logs_slide ON qc_logs(slide_id)');

  // Processing Records
  await db.execute('''
    CREATE TABLE IF NOT EXISTS processing_records (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      accession_id INTEGER NOT NULL,
      processor_id TEXT,
      start_time DATETIME,
      end_time DATETIME,
      reagent_lots TEXT,
      program_name TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      FOREIGN KEY (accession_id) REFERENCES accessions(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_processing_accession ON processing_records(accession_id)');

  // Grossing Records
  await db.execute('''
    CREATE TABLE IF NOT EXISTS grossing_records (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      accession_id INTEGER NOT NULL,
      specimen_part_id INTEGER,
      gross_description TEXT NOT NULL,
      dictation_path TEXT,
      number_of_blocks INTEGER DEFAULT 0,
      grossed_by INTEGER NOT NULL,
      grossed_date DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (accession_id) REFERENCES accessions(id),
      FOREIGN KEY (specimen_part_id) REFERENCES specimen_parts(id),
      FOREIGN KEY (grossed_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_grossing_accession ON grossing_records(accession_id)');

  // Reports
  await db.execute('''
    CREATE TABLE IF NOT EXISTS reports (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      order_id INTEGER NOT NULL,
      accession_id INTEGER NOT NULL,
      report_version INTEGER DEFAULT 1,
      report_type TEXT DEFAULT 'final' CHECK(report_type IN ('preliminary', 'final', 'amended', 'addendum')),
      diagnosis TEXT,
      microscopic_description TEXT,
      gross_description TEXT,
      clinical_information TEXT,
      clinician_call_log TEXT,
      signed_by INTEGER,
      signed_date DATETIME,
      is_locked INTEGER DEFAULT 0,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (order_id) REFERENCES orders(id),
      FOREIGN KEY (accession_id) REFERENCES accessions(id),
      FOREIGN KEY (signed_by) REFERENCES users(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_reports_order ON reports(order_id)');

  // Report Delivery
  await db.execute('''
    CREATE TABLE IF NOT EXISTS report_deliveries (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      report_id INTEGER NOT NULL,
      delivery_channel TEXT NOT NULL CHECK(delivery_channel IN ('portal', 'email', 'sms', 'whatsapp', 'pdf', 'emr_api')),
      delivery_status TEXT DEFAULT 'pending' CHECK(delivery_status IN ('pending', 'sent', 'delivered', 'failed')),
      recipient TEXT,
      delivery_date DATETIME,
      delivery_metadata TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      created_by INTEGER,
      FOREIGN KEY (report_id) REFERENCES reports(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_deliveries_report ON report_deliveries(report_id)');

  // Chain of Custody
  await db.execute('''
    CREATE TABLE IF NOT EXISTS chain_of_custody (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      order_id INTEGER NOT NULL,
      event_type TEXT NOT NULL CHECK(event_type IN ('pickup', 'delivery', 'transfer', 'return')),
      courier_id INTEGER,
      location TEXT,
      gps_latitude REAL,
      gps_longitude REAL,
      timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
      notes TEXT,
      created_by INTEGER,
      FOREIGN KEY (order_id) REFERENCES orders(id),
      FOREIGN KEY (courier_id) REFERENCES users(id),
      FOREIGN KEY (created_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_custody_order ON chain_of_custody(order_id)');

  // Archive Locations
  await db.execute('''
    CREATE TABLE IF NOT EXISTS archive_locations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      slide_id INTEGER,
      block_id INTEGER,
      box_number TEXT,
      cabinet_number TEXT,
      room_number TEXT,
      shelf_number TEXT,
      archived_date DATETIME DEFAULT CURRENT_TIMESTAMP,
      archived_by INTEGER NOT NULL,
      FOREIGN KEY (slide_id) REFERENCES slides(id),
      FOREIGN KEY (block_id) REFERENCES blocks(id),
      FOREIGN KEY (archived_by) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_archive_slide ON archive_locations(slide_id)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_archive_block ON archive_locations(block_id)');

  // Disposal Logs
  await db.execute('''
    CREATE TABLE IF NOT EXISTS disposal_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      slide_id INTEGER,
      block_id INTEGER,
      disposal_method TEXT NOT NULL CHECK(disposal_method IN ('incineration', 'autoclave', 'chemical', 'other')),
      disposal_date DATETIME NOT NULL,
      disposal_officer INTEGER NOT NULL,
      disposal_reason TEXT,
      retention_period_years INTEGER,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (slide_id) REFERENCES slides(id),
      FOREIGN KEY (block_id) REFERENCES blocks(id),
      FOREIGN KEY (disposal_officer) REFERENCES users(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_disposal_slide ON disposal_logs(slide_id)');

  // Sync Queue (for offline-first sync)
  await db.execute('''
    CREATE TABLE IF NOT EXISTS sync_queue (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      table_name TEXT NOT NULL,
      record_id INTEGER NOT NULL,
      operation TEXT NOT NULL CHECK(operation IN ('insert', 'update', 'delete')),
      data TEXT NOT NULL,
      status TEXT DEFAULT 'pending' CHECK(status IN ('pending', 'syncing', 'synced', 'failed')),
      retry_count INTEGER DEFAULT 0,
      error_message TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      synced_at DATETIME
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_sync_queue_status ON sync_queue(status)');

  // LIMS: Samples
  await db.execute('''
    CREATE TABLE IF NOT EXISTS lims_samples (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      sample_id TEXT UNIQUE NOT NULL,
      sample_type TEXT NOT NULL,
      patient_id TEXT,
      collection_date TEXT,
      received_date TEXT,
      status TEXT DEFAULT 'active',
      notes TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_samples_sample_id ON lims_samples(sample_id)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_samples_status ON lims_samples(status)');

  // LIMS: Aliquots
  await db.execute('''
    CREATE TABLE IF NOT EXISTS lims_aliquots (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      sample_id INTEGER NOT NULL,
      aliquot_id TEXT UNIQUE NOT NULL,
      volume REAL,
      volume_unit TEXT,
      freezer TEXT,
      rack TEXT,
      box TEXT,
      position TEXT,
      status TEXT DEFAULT 'available',
      notes TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      FOREIGN KEY (sample_id) REFERENCES lims_samples(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_aliquots_sample_id ON lims_aliquots(sample_id)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_aliquots_aliquot_id ON lims_aliquots(aliquot_id)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_aliquots_status ON lims_aliquots(status)');

  // LIMS: Workflow Templates
  await db.execute('''
    CREATE TABLE IF NOT EXISTS lims_workflow_templates (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      type TEXT NOT NULL,
      description TEXT,
      user_group TEXT,
      active INTEGER DEFAULT 1,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_templates_type ON lims_workflow_templates(type)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_templates_active ON lims_workflow_templates(active)');

  // LIMS: Workflow Tasks
  await db.execute('''
    CREATE TABLE IF NOT EXISTS lims_workflow_tasks (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      template_id INTEGER NOT NULL,
      name TEXT NOT NULL,
      type TEXT NOT NULL,
      order_index INTEGER NOT NULL,
      required INTEGER DEFAULT 1,
      config TEXT,
      description TEXT,
      FOREIGN KEY (template_id) REFERENCES lims_workflow_templates(id) ON DELETE CASCADE
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_tasks_template ON lims_workflow_tasks(template_id)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_tasks_order ON lims_workflow_tasks(template_id, order_index)');

  // LIMS: Workflow Executions
  await db.execute('''
    CREATE TABLE IF NOT EXISTS lims_workflow_executions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      template_id INTEGER NOT NULL,
      execution_id TEXT UNIQUE NOT NULL,
      status TEXT DEFAULT 'pending',
      user_id INTEGER,
      user_name TEXT,
      aliquot_ids TEXT,
      current_step INTEGER DEFAULT 0,
      data TEXT,
      results TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      started_at DATETIME,
      completed_at DATETIME,
      error_message TEXT,
      FOREIGN KEY (template_id) REFERENCES lims_workflow_templates(id)
    )
  ''');

  await db.execute('CREATE INDEX IF NOT EXISTS idx_executions_template ON lims_workflow_executions(template_id)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_executions_status ON lims_workflow_executions(status)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_executions_user ON lims_workflow_executions(user_id)');
  await db.execute('CREATE INDEX IF NOT EXISTS idx_executions_created ON lims_workflow_executions(created_at)');
}

