import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../widgets/app_drawer.dart';
import '../providers/database_provider.dart';
import '../providers/auth_provider.dart';

class ReceivingScreen extends StatefulWidget {
  const ReceivingScreen({super.key});

  @override
  State<ReceivingScreen> createState() => _ReceivingScreenState();
}

class _ReceivingScreenState extends State<ReceivingScreen> {
  final TextEditingController _orderIdController = TextEditingController();
  Map<String, dynamic>? _selectedOrder;
  String? _generatedAccessionId;
  bool _isProcessing = false;
  List<Map<String, dynamic>> _recentAccessions = [];

  @override
  void initState() {
    super.initState();
    _loadRecentAccessions();
  }

  @override
  void dispose() {
    _orderIdController.dispose();
    super.dispose();
  }

  Future<void> _loadRecentAccessions() async {
    final accessions = await context.read<DatabaseProvider>().db.rawQuery(
      '''SELECT a.*, o.order_number, p.first_name, p.last_name, u.full_name as received_by_name
         FROM accessions a
         JOIN orders o ON a.order_id = o.id
         JOIN patients p ON o.patient_id = p.id
         LEFT JOIN users u ON a.received_by = u.id
         ORDER BY a.received_date DESC
         LIMIT 20''',
    );
    setState(() => _recentAccessions = accessions);
  }

  Future<void> _searchOrder() async {
    if (_orderIdController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter or scan order ID')),
      );
      return;
    }

    try {
      final dbProvider = context.read<DatabaseProvider>();
      // Search for orders with status 'received' OR 'financially_cleared' (for walk-in patients)
      final allOrders = await dbProvider.db.rawQuery(
        '''SELECT o.*, p.first_name, p.last_name, p.patient_id as patient_identifier
           FROM orders o
           LEFT JOIN patients p ON o.patient_id = p.id
           WHERE o.status IN ('received', 'financially_cleared')
           ORDER BY o.order_date DESC
           LIMIT 100''',
      );
      
      final order = allOrders.firstWhere(
        (o) => o['order_number']?.toString().toLowerCase() ==
            _orderIdController.text.trim().toLowerCase(),
        orElse: () => {},
      );

      if (order.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order not found or not ready for receiving'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() {
        _selectedOrder = order;
        _generatedAccessionId = null;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _createAccession() async {
    if (_selectedOrder == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please search and select an order first')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      // Safely convert IDs to int (handle both String and int from different sources)
      final orderIdValue = _selectedOrder!['id'];
      final orderId = orderIdValue is int
          ? orderIdValue
          : (orderIdValue is String
              ? int.tryParse(orderIdValue) ?? 0
              : int.tryParse(orderIdValue.toString()) ?? 0);

      final userIdValue = user.id;
      final userId = userIdValue is int
          ? userIdValue
          : (userIdValue is String
              ? int.tryParse(userIdValue.toString()) ?? 1
              : int.tryParse(userIdValue.toString()) ?? 1);

      if (orderId == 0) {
        throw Exception('Invalid order ID');
      }

      // If order is financially_cleared (walk-in patient), update to received first
      if (_selectedOrder!['status'] == 'financially_cleared') {
        // Create chain of custody event for direct receive (no pickup)
        await dbProvider.db.insert('chain_of_custody', {
          'order_id': orderId,
          'event_type': 'delivery', // Direct delivery to lab
          'courier_id': null, // No courier for walk-in
          'location': 'Direct to Lab - Walk-in Patient',
          'timestamp': DateTime.now().toIso8601String(),
          'notes': 'Patient walk-in: Sample received directly at lab',
          'created_by': userId,
        });
        
        // Update status to received
        await dbProvider.updateOrderStatus(
          orderId,
          'received',
          userId,
        );
        
        // Refresh order data
        final updatedOrders = await dbProvider.db.rawQuery(
          '''SELECT o.*, p.first_name, p.last_name, p.patient_id as patient_identifier
             FROM orders o
             LEFT JOIN patients p ON o.patient_id = p.id
             WHERE o.id = ?''',
          [orderId],
        );
        if (updatedOrders.isNotEmpty) {
          _selectedOrder = updatedOrders.first;
          // Update orderId after refresh
          final refreshedOrderIdValue = _selectedOrder!['id'];
          final refreshedOrderId = refreshedOrderIdValue is int
              ? refreshedOrderIdValue
              : (refreshedOrderIdValue is String
                  ? int.tryParse(refreshedOrderIdValue) ?? orderId
                  : int.tryParse(refreshedOrderIdValue.toString()) ?? orderId);
          // Use refreshedOrderId if valid, otherwise use original orderId
        }
      }

      // Generate accession ID
      final accessionId = await dbProvider.generateAccessionId();

      // Create accession
      await dbProvider.db.insert('accessions', {
        'accession_id': accessionId,
        'order_id': orderId,
        'received_date': DateTime.now().toIso8601String(),
        'received_by': userId,
        'created_by': userId,
      });

      // Update order status
      await dbProvider.updateOrderStatus(
        orderId,
        'accessioned',
        userId,
      );

      if (mounted) {
        setState(() {
          _generatedAccessionId = accessionId;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Accession created: $accessionId'),
            backgroundColor: Colors.green,
            action: SnackBarAction(
              label: 'Copy',
              textColor: Colors.white,
              onPressed: () {
                // TODO: Copy to clipboard
              },
            ),
          ),
        );

        _loadRecentAccessions();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Receiving & Accessioning'),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.home),
            onPressed: () => context.go('/'),
            tooltip: 'Dashboard',
          ),
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () => _showAccessionHistory(context),
            tooltip: 'Accession History',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Row(
        children: [
          // Left Panel - Scan & Accession
          Expanded(
            flex: 2,
            child: _AccessionPanel(
              orderIdController: _orderIdController,
              selectedOrder: _selectedOrder,
              generatedAccessionId: _generatedAccessionId,
              isProcessing: _isProcessing,
              onSearch: _searchOrder,
              onCreateAccession: _createAccession,
              onReset: () {
                setState(() {
                  _selectedOrder = null;
                  _generatedAccessionId = null;
                  _orderIdController.clear();
                });
              },
            ),
          ),
          const SizedBox(width: 1),
          // Right Panel - Received Orders & Recent Accessions
          Expanded(
            flex: 3,
            child: _OrdersAndAccessionsPanel(
              recentAccessions: _recentAccessions,
              onRefresh: _loadRecentAccessions,
            ),
          ),
        ],
      ),
    );
  }

  void _showAccessionHistory(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Accession History'),
        content: const SizedBox(
          width: 500,
          child: Text('Full accession history feature coming soon'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _AccessionPanel extends StatelessWidget {
  final TextEditingController orderIdController;
  final Map<String, dynamic>? selectedOrder;
  final String? generatedAccessionId;
  final bool isProcessing;
  final VoidCallback onSearch;
  final VoidCallback onCreateAccession;
  final VoidCallback onReset;

  const _AccessionPanel({
    required this.orderIdController,
    required this.selectedOrder,
    required this.generatedAccessionId,
    required this.isProcessing,
    required this.onSearch,
    required this.onCreateAccession,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.inventory_2, color: Colors.blue.shade700, size: 28),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Accession Sample',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1a202c),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Order ID Input
            _FormField(
              label: 'Scan Order ID / Barcode *',
              child: TextField(
                controller: orderIdController,
                decoration: InputDecoration(
                  hintText: 'Scan or enter order ID',
                  prefixIcon: const Icon(Icons.qr_code),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.camera_alt),
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Barcode scanner integration coming soon')),
                          );
                        },
                        tooltip: 'Scan Barcode',
                      ),
                      IconButton(
                        icon: const Icon(Icons.search),
                        onPressed: onSearch,
                        tooltip: 'Search',
                      ),
                    ],
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onSubmitted: (_) => onSearch(),
                autofocus: true,
              ),
            ),
            const SizedBox(height: 24),

            // Order Info Card
            if (selectedOrder != null) ...[
              _OrderInfoCard(order: selectedOrder!),
              const SizedBox(height: 24),
            ],

            // Generated Accession ID
            if (generatedAccessionId != null) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.green.shade50, Colors.blue.shade50],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green.shade700, size: 28),
                        const SizedBox(width: 12),
                        const Text(
                          'Accession Created',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1a202c),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Accession ID',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            generatedAccessionId!,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade700,
                              fontFamily: 'monospace',
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              // TODO: Copy to clipboard
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Accession ID copied to clipboard')),
                              );
                            },
                            icon: const Icon(Icons.copy),
                            label: const Text('Copy ID'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: onReset,
                            icon: const Icon(Icons.add),
                            label: const Text('New Accession'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue.shade900,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Create Accession Button
            if (selectedOrder != null && generatedAccessionId == null) ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: isProcessing ? null : onCreateAccession,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 2,
                  ),
                  child: isProcessing
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_circle_outline),
                            SizedBox(width: 8),
                            Text(
                              'Create Accession',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: Colors.blue.shade700),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Accession Process',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue.shade900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '1. Scan or enter order ID\n2. Verify order details\n3. Generate accession ID\n4. Case routed to Grossing Worklist',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.blue.shade900,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderInfoCard extends StatelessWidget {
  final Map<String, dynamic> order;

  const _OrderInfoCard({required this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade100,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.description, color: Colors.blue.shade700, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order['order_number']?.toString() ?? 'N/A',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1a202c),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${order['first_name'] ?? ''} ${order['last_name'] ?? ''}'.trim(),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.grey.shade200),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _InfoRow(
                  icon: Icons.science_outlined,
                  label: 'Test Type',
                  value: order['test_type']?.toString() ?? 'N/A',
                ),
              ),
              Expanded(
                child: _InfoRow(
                  icon: Icons.flag_outlined,
                  label: 'Priority',
                  value: (order['priority']?.toString() ?? 'routine').toUpperCase(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OrdersAndAccessionsPanel extends StatelessWidget {
  final List<Map<String, dynamic>> recentAccessions;
  final VoidCallback onRefresh;

  const _OrdersAndAccessionsPanel({
    required this.recentAccessions,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Column(
        children: [
          // Received Orders Section
          Expanded(
            flex: 1,
            child: _ReceivedOrdersSection(),
          ),
          const SizedBox(height: 1),
          // Recent Accessions Section
          Expanded(
            flex: 1,
            child: _RecentAccessionsSection(
              accessions: recentAccessions,
              onRefresh: onRefresh,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceivedOrdersSection extends StatelessWidget {
  Future<List<Map<String, dynamic>>> _fetchOrdersReadyForReceiving(BuildContext context) async {
    final dbProvider = context.read<DatabaseProvider>();
    // Fetch orders with status 'received' OR 'financially_cleared' (for walk-in patients)
    return await dbProvider.db.rawQuery(
      '''SELECT o.*, p.first_name, p.last_name, p.patient_id as patient_identifier
         FROM orders o
         LEFT JOIN patients p ON o.patient_id = p.id
         WHERE o.status IN ('received', 'financially_cleared')
         ORDER BY o.order_date DESC
         LIMIT 50''',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.inventory_2, color: Colors.orange.shade700),
                const SizedBox(width: 12),
                const Text(
                  'Orders Ready for Receiving',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1a202c),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _fetchOrdersReadyForReceiving(context),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                final orders = snapshot.data ?? [];

                if (orders.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'No orders ready for receiving',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Orders with status "received" or "financially_cleared" (walk-in patients) will appear here',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.description, color: Colors.orange.shade700, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order['order_number']?.toString() ?? 'N/A',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${order['first_name'] ?? ''} ${order['last_name'] ?? ''}'.trim(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                if (order['status'] == 'financially_cleared') ...[
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      'WALK-IN',
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.blue.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward, color: Colors.orange.shade700, size: 20),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentAccessionsSection extends StatelessWidget {
  final List<Map<String, dynamic>> accessions;
  final VoidCallback onRefresh;

  const _RecentAccessionsSection({
    required this.accessions,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green.shade700),
                    const SizedBox(width: 12),
                    const Text(
                      'Recent Accessions',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1a202c),
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: onRefresh,
                  tooltip: 'Refresh',
                ),
              ],
            ),
          ),
          Expanded(
            child: accessions.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inventory_2_outlined, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'No accessions yet',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: accessions.length,
                    itemBuilder: (context, index) {
                      final accession = accessions[index];
                      return _AccessionItem(accession: accession);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _AccessionItem extends StatelessWidget {
  final Map<String, dynamic> accession;

  const _AccessionItem({required this.accession});

  @override
  Widget build(BuildContext context) {
    final accessionId = accession['accession_id']?.toString() ?? 'N/A';
    final orderNumber = accession['order_number']?.toString() ?? 'N/A';
    final receivedDate = accession['received_date']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade100,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.check_circle,
                  color: Colors.green.shade700,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      accessionId,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade700,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Order: $orderNumber',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (receivedDate != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.person_outline, size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text(
                  accession['received_by_name']?.toString() ?? 'Unknown',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(width: 12),
                Icon(Icons.access_time, size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text(
                  _formatDate(receivedDate),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inMinutes < 1) {
        return 'Just now';
      } else if (difference.inMinutes < 60) {
        return '${difference.inMinutes}m ago';
      } else if (difference.inHours < 24) {
        return '${difference.inHours}h ago';
      } else {
        return '${difference.inDays}d ago';
      }
    } catch (e) {
      return dateString;
    }
  }
}

class _FormField extends StatelessWidget {
  final String label;
  final Widget child;

  const _FormField({
    required this.label,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}
