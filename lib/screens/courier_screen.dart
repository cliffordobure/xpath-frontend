import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../widgets/app_drawer.dart';
import '../providers/database_provider.dart';
import '../providers/auth_provider.dart';

class CourierScreen extends StatefulWidget {
  const CourierScreen({super.key});

  @override
  State<CourierScreen> createState() => _CourierScreenState();
}

class _CourierScreenState extends State<CourierScreen> {
  final TextEditingController _orderIdController = TextEditingController();
  String _eventType = 'pickup';
  String _location = '';
  bool _isProcessing = false;
  List<Map<String, dynamic>> _recentEvents = [];

  @override
  void initState() {
    super.initState();
    _loadRecentEvents();
  }

  @override
  void dispose() {
    _orderIdController.dispose();
    super.dispose();
  }

  Future<void> _loadRecentEvents() async {
    final events = await context.read<DatabaseProvider>().db.rawQuery(
      '''SELECT coc.*, o.order_number, u.full_name as courier_name
         FROM chain_of_custody coc
         JOIN orders o ON coc.order_id = o.id
         LEFT JOIN users u ON coc.courier_id = u.id
         ORDER BY coc.timestamp DESC
         LIMIT 20''',
    );
    setState(() => _recentEvents = events);
  }

  Future<void> _processEvent() async {
    if (_orderIdController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter or scan order ID')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();

      // Find order by order number
      final orders = await dbProvider.getOrders();
      final order = orders.firstWhere(
        (o) => o['order_number']?.toString().toLowerCase() ==
            _orderIdController.text.trim().toLowerCase(),
        orElse: () => {},
      );

      if (order.isEmpty) {
        throw Exception('Order not found');
      }

      // Safely convert IDs to int (handle both String and int from different sources)
      final orderIdValue = order['id'];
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

      // Create chain of custody event
      await dbProvider.db.insert('chain_of_custody', {
        'order_id': orderId,
        'event_type': _eventType,
        'courier_id': userId,
        'location': _location.isEmpty ? null : _location,
        'timestamp': DateTime.now().toIso8601String(),
        'created_by': userId,
      });

      // Update order status
      if (_eventType == 'pickup') {
        await dbProvider.updateOrderStatus(
          orderId,
          'sample_in_transit',
          userId,
        );
      } else if (_eventType == 'delivery') {
        await dbProvider.updateOrderStatus(
          orderId,
          'received',
          userId,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_eventType == 'pickup' ? 'Pickup' : 'Delivery'} recorded successfully'),
            backgroundColor: Colors.green,
          ),
        );

        _orderIdController.clear();
        _location = '';
        _loadRecentEvents();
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
        title: const Text('Courier & Chain of Custody'),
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
            onPressed: () => _showCustodyHistory(context),
            tooltip: 'Custody History',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Row(
        children: [
          // Left Panel - Scan/Input
          Expanded(
            flex: 2,
            child: _ScanPanel(
              orderIdController: _orderIdController,
              eventType: _eventType,
              location: _location,
              isProcessing: _isProcessing,
              onEventTypeChanged: (value) => setState(() => _eventType = value),
              onLocationChanged: (value) => setState(() => _location = value),
              onProcess: _processEvent,
            ),
          ),
          const SizedBox(width: 1),
          // Right Panel - Available Orders & Recent Events
          Expanded(
            flex: 3,
            child: _OrdersAndEventsPanel(
              recentEvents: _recentEvents,
              onRefresh: _loadRecentEvents,
            ),
          ),
        ],
      ),
    );
  }

  void _showCustodyHistory(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chain of Custody History'),
        content: const SizedBox(
          width: 500,
          child: Text('Full custody history feature coming soon'),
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

class _ScanPanel extends StatelessWidget {
  final TextEditingController orderIdController;
  final String eventType;
  final String location;
  final bool isProcessing;
  final Function(String) onEventTypeChanged;
  final Function(String) onLocationChanged;
  final VoidCallback onProcess;

  const _ScanPanel({
    required this.orderIdController,
    required this.eventType,
    required this.location,
    required this.isProcessing,
    required this.onEventTypeChanged,
    required this.onLocationChanged,
    required this.onProcess,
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
                  child: Icon(Icons.qr_code_scanner, color: Colors.blue.shade700, size: 28),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Scan Order',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1a202c),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Event Type Selection
            _FormField(
              label: 'Event Type *',
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _EventTypeButton(
                        label: 'Pickup',
                        icon: Icons.upload,
                        value: 'pickup',
                        selected: eventType == 'pickup',
                        color: Colors.blue,
                        onTap: () => onEventTypeChanged('pickup'),
                      ),
                    ),
                    Expanded(
                      child: _EventTypeButton(
                        label: 'Delivery',
                        icon: Icons.download,
                        value: 'delivery',
                        selected: eventType == 'delivery',
                        color: Colors.green,
                        onTap: () => onEventTypeChanged('delivery'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Order ID Input
            _FormField(
              label: 'Order ID / Barcode *',
              child: TextField(
                controller: orderIdController,
                decoration: InputDecoration(
                  hintText: 'Scan or enter order ID',
                  prefixIcon: const Icon(Icons.qr_code),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.camera_alt),
                    onPressed: () {
                      // TODO: Open barcode scanner
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Barcode scanner integration coming soon')),
                      );
                    },
                    tooltip: 'Scan Barcode',
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onSubmitted: (_) => onProcess(),
                autofocus: true,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Use barcode scanner or manually enter order number',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 24),

            // Location Input
            _FormField(
              label: 'Location (Optional)',
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'e.g., Clinic ABC, Lab Reception',
                  prefixIcon: const Icon(Icons.location_on),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onChanged: onLocationChanged,
              ),
            ),
            const SizedBox(height: 32),

            // Process Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isProcessing ? null : onProcess,
                style: ElevatedButton.styleFrom(
                  backgroundColor: eventType == 'pickup' ? Colors.blue.shade900 : Colors.green.shade700,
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
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(eventType == 'pickup' ? Icons.upload : Icons.download),
                          const SizedBox(width: 8),
                          Text(
                            'Record ${eventType == 'pickup' ? 'Pickup' : 'Delivery'}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 24),

            // Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue.shade700),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'All custody events are logged immutably for audit and compliance purposes.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blue.shade900,
                      ),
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

class _EventTypeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final String value;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _EventTypeButton({
    required this.label,
    required this.icon,
    required this.value,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.1) : Colors.transparent,
          border: Border(
            right: BorderSide(color: Colors.grey.shade300),
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: selected ? color : Colors.grey.shade600,
              size: 32,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                color: selected ? color : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrdersAndEventsPanel extends StatelessWidget {
  final List<Map<String, dynamic>> recentEvents;
  final VoidCallback onRefresh;

  const _OrdersAndEventsPanel({
    required this.recentEvents,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Column(
        children: [
          // Available Orders Section
          Expanded(
            flex: 1,
            child: _AvailableOrdersSection(),
          ),
          const SizedBox(height: 1),
          // Recent Events Section
          Expanded(
            flex: 1,
            child: _RecentEventsSection(
              events: recentEvents,
              onRefresh: onRefresh,
            ),
          ),
        ],
      ),
    );
  }
}

class _AvailableOrdersSection extends StatelessWidget {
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
              children: [
                Icon(Icons.local_shipping, color: Colors.green.shade700),
                const SizedBox(width: 12),
                const Text(
                  'Available for Pickup',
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
              future: context.read<DatabaseProvider>().getOrders(status: 'financially_cleared'),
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
                        Icon(Icons.check_circle_outline, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'No orders available',
                          style: TextStyle(color: Colors.grey.shade600),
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
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.description, color: Colors.green.shade700, size: 20),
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
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward, color: Colors.green.shade700, size: 20),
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

class _RecentEventsSection extends StatelessWidget {
  final List<Map<String, dynamic>> events;
  final VoidCallback onRefresh;

  const _RecentEventsSection({
    required this.events,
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
              color: Colors.blue.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.history, color: Colors.blue.shade700),
                    const SizedBox(width: 12),
                    const Text(
                      'Recent Custody Events',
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
            child: events.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.history, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'No events yet',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: events.length,
                    itemBuilder: (context, index) {
                      final event = events[index];
                      return _CustodyEventItem(event: event);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _CustodyEventItem extends StatelessWidget {
  final Map<String, dynamic> event;

  const _CustodyEventItem({required this.event});

  @override
  Widget build(BuildContext context) {
    final eventType = event['event_type']?.toString() ?? 'unknown';
    final isPickup = eventType == 'pickup';
    final timestamp = event['timestamp']?.toString();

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
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (isPickup ? Colors.blue : Colors.green).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              isPickup ? Icons.upload : Icons.download,
              color: isPickup ? Colors.blue : Colors.green,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      event['order_number']?.toString() ?? 'N/A',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: (isPickup ? Colors.blue : Colors.green).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        eventType.toUpperCase(),
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: isPickup ? Colors.blue : Colors.green,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (event['location'] != null)
                  Text(
                    '📍 ${event['location']}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade600,
                    ),
                  ),
                if (timestamp != null)
                  Text(
                    _formatTimestamp(timestamp),
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey.shade500,
                    ),
                  ),
              ],
            ),
          ),
          if (event['courier_name'] != null)
            Text(
              event['courier_name'],
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey.shade600,
              ),
            ),
        ],
      ),
    );
  }

  String _formatTimestamp(String timestamp) {
    try {
      final date = DateTime.parse(timestamp);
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
      return timestamp;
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
