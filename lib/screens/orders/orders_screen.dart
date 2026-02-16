import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../widgets/app_drawer.dart';
import '../../providers/database_provider.dart';
import 'create_order_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _selectedStatus = 'all';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Orders'),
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
            icon: const Icon(Icons.filter_list_rounded),
            onPressed: () => _showFilterDialog(context),
            tooltip: 'Filter',
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => context.push('/orders/create'),
            tooltip: 'Create Order',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Column(
        children: [
          // Search Bar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search orders by number, patient name...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.blue.shade700, width: 2),
                ),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              onChanged: (value) {
                setState(() => _searchQuery = value);
              },
            ),
          ),

          // Status Filter Chips
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.white,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _StatusChip(
                    label: 'All',
                    value: 'all',
                    selected: _selectedStatus == 'all',
                    onSelected: (value) => setState(() => _selectedStatus = value),
                  ),
                  const SizedBox(width: 8),
                  _StatusChip(
                    label: 'Created',
                    value: 'order_created',
                    selected: _selectedStatus == 'order_created',
                    color: Colors.grey,
                    onSelected: (value) => setState(() => _selectedStatus = value),
                  ),
                  const SizedBox(width: 8),
                  _StatusChip(
                    label: 'Financial Hold',
                    value: 'financial_hold',
                    selected: _selectedStatus == 'financial_hold',
                    color: Colors.red,
                    onSelected: (value) => setState(() => _selectedStatus = value),
                  ),
                  const SizedBox(width: 8),
                  _StatusChip(
                    label: 'In Progress',
                    value: 'in_progress',
                    selected: _selectedStatus == 'in_progress',
                    color: Colors.orange,
                    onSelected: (value) => setState(() => _selectedStatus = value),
                  ),
                  const SizedBox(width: 8),
                  _StatusChip(
                    label: 'Under Review',
                    value: 'under_review',
                    selected: _selectedStatus == 'under_review',
                    color: Colors.amber,
                    onSelected: (value) => setState(() => _selectedStatus = value),
                  ),
                  const SizedBox(width: 8),
                  _StatusChip(
                    label: 'Reported',
                    value: 'reported',
                    selected: _selectedStatus == 'reported',
                    color: Colors.blue,
                    onSelected: (value) => setState(() => _selectedStatus = value),
                  ),
                ],
              ),
            ),
          ),

          // Orders List
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _getFilteredOrders(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return _ErrorView(error: snapshot.error.toString());
                }

                final orders = snapshot.data ?? [];

                if (orders.isEmpty) {
                  return _EmptyOrdersView();
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    setState(() {});
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: orders.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      return _OrderCard(order: orders[index]);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _getFilteredOrders() async {
    final dbProvider = context.read<DatabaseProvider>();
    List<Map<String, dynamic>> orders;

    if (_selectedStatus == 'all') {
      orders = await dbProvider.getOrders();
    } else if (_selectedStatus == 'in_progress') {
      final allOrders = await dbProvider.getOrders();
      orders = allOrders.where((o) => [
        'accessioned',
        'grossed',
        'processing',
        'embedded',
        'sectioned',
        'stained',
      ].contains(o['status'])).toList();
    } else {
      orders = await dbProvider.getOrders(status: _selectedStatus);
    }

    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      orders = orders.where((order) {
        final orderNumber = order['order_number']?.toString().toLowerCase() ?? '';
        final patientName = '${order['first_name']} ${order['last_name']}'.toLowerCase();
        return orderNumber.contains(query) || patientName.contains(query);
      }).toList();
    }

    return orders;
  }

  void _showFilterDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Filter Orders'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('All Orders'),
              leading: Radio<String>(
                value: 'all',
                groupValue: _selectedStatus,
                onChanged: (value) {
                  setState(() => _selectedStatus = value!);
                  Navigator.pop(context);
                },
              ),
            ),
            ListTile(
              title: const Text('Financial Hold'),
              leading: Radio<String>(
                value: 'financial_hold',
                groupValue: _selectedStatus,
                onChanged: (value) {
                  setState(() => _selectedStatus = value!);
                  Navigator.pop(context);
                },
              ),
            ),
            ListTile(
              title: const Text('Under Review'),
              leading: Radio<String>(
                value: 'under_review',
                groupValue: _selectedStatus,
                onChanged: (value) {
                  setState(() => _selectedStatus = value!);
                  Navigator.pop(context);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final String value;
  final bool selected;
  final Color? color;
  final Function(String) onSelected;

  const _StatusChip({
    required this.label,
    required this.value,
    required this.selected,
    this.color,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(value),
      selectedColor: color?.withOpacity(0.2) ?? Colors.blue.shade100,
      checkmarkColor: color ?? Colors.blue,
      labelStyle: TextStyle(
        color: selected ? (color ?? Colors.blue) : Colors.grey.shade700,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
      side: BorderSide(
        color: selected ? (color ?? Colors.blue) : Colors.grey.shade300,
        width: selected ? 1.5 : 1,
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;

  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    final status = order['status']?.toString() ?? 'unknown';
    final orderNumber = order['order_number']?.toString() ?? 'N/A';
    final patientName = '${order['first_name'] ?? ''} ${order['last_name'] ?? ''}'.trim();
    final testType = order['test_type']?.toString() ?? 'N/A';
    final priority = order['priority']?.toString() ?? 'routine';
    final orderDate = order['order_date']?.toString();

    final statusConfig = _getStatusConfig(status);
    final priorityConfig = _getPriorityConfig(priority);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () {
          // TODO: Navigate to order details
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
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
                      color: statusConfig['color'].withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      statusConfig['icon'],
                      color: statusConfig['color'],
                      size: 24,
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
                              orderNumber,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1a202c),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: priorityConfig['color'].withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                priority.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  color: priorityConfig['color'],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          patientName.isEmpty ? 'Unknown Patient' : patientName,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: statusConfig['color'].withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      statusConfig['label'],
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: statusConfig['color'],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(color: Colors.grey.shade200, height: 1),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _InfoItem(
                      icon: Icons.science_outlined,
                      label: 'Test Type',
                      value: testType,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _InfoItem(
                      icon: Icons.calendar_today_outlined,
                      label: 'Order Date',
                      value: _formatDate(orderDate),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _getStatusConfig(String status) {
    switch (status) {
      case 'order_created':
        return {
          'color': Colors.grey,
          'icon': Icons.create_outlined,
          'label': 'Created',
        };
      case 'financial_hold':
        return {
          'color': Colors.red,
          'icon': Icons.payment_outlined,
          'label': 'Financial Hold',
        };
      case 'financially_cleared':
        return {
          'color': Colors.green,
          'icon': Icons.check_circle_outline,
          'label': 'Cleared',
        };
      case 'sample_in_transit':
        return {
          'color': Colors.blue,
          'icon': Icons.local_shipping_outlined,
          'label': 'In Transit',
        };
      case 'received':
        return {
          'color': Colors.blue,
          'icon': Icons.inventory_2_outlined,
          'label': 'Received',
        };
      case 'accessioned':
        return {
          'color': Colors.cyan,
          'icon': Icons.assignment_outlined,
          'label': 'Accessioned',
        };
      case 'grossed':
        return {
          'color': Colors.purple,
          'icon': Icons.cut_outlined,
          'label': 'Grossed',
        };
      case 'processing':
        return {
          'color': Colors.orange,
          'icon': Icons.settings_outlined,
          'label': 'Processing',
        };
      case 'embedded':
        return {
          'color': Colors.orange,
          'icon': Icons.crop_outlined,
          'label': 'Embedded',
        };
      case 'sectioned':
        return {
          'color': Colors.orange,
          'icon': Icons.content_cut_outlined,
          'label': 'Sectioned',
        };
      case 'stained':
        return {
          'color': Colors.orange,
          'icon': Icons.palette_outlined,
          'label': 'Stained',
        };
      case 'scanned':
        return {
          'color': Colors.teal,
          'icon': Icons.scanner_outlined,
          'label': 'Scanned',
        };
      case 'under_review':
        return {
          'color': Colors.amber,
          'icon': Icons.medical_services_outlined,
          'label': 'Under Review',
        };
      case 'reported':
        return {
          'color': Colors.blue,
          'icon': Icons.description_outlined,
          'label': 'Reported',
        };
      case 'released':
        return {
          'color': Colors.green,
          'icon': Icons.check_circle_outline,
          'label': 'Released',
        };
      default:
        return {
          'color': Colors.grey,
          'icon': Icons.circle_outlined,
          'label': status.replaceAll('_', ' ').toUpperCase(),
        };
    }
  }

  Map<String, dynamic> _getPriorityConfig(String priority) {
    switch (priority) {
      case 'urgent':
        return {'color': Colors.orange};
      case 'stat':
        return {'color': Colors.red};
      default:
        return {'color': Colors.grey};
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'N/A';
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays == 0) {
        return 'Today';
      } else if (difference.inDays == 1) {
        return 'Yesterday';
      } else if (difference.inDays < 7) {
        return '${difference.inDays}d ago';
      } else {
        final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        return '${months[date.month - 1]} ${date.day}, ${date.year}';
      }
    } catch (e) {
      return dateString;
    }
  }
}

class _InfoItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade600),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey.shade500,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyOrdersView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.description_outlined,
                size: 64,
                color: Colors.blue.shade300,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'No orders found',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Create your first order to get started',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => context.push('/orders/create'),
              icon: const Icon(Icons.add),
              label: const Text('Create New Order'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade900,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String error;

  const _ErrorView({required this.error});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline,
                size: 64,
                color: Colors.red.shade300,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Something went wrong',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1a202c),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(context).pushReplacementNamed('/orders'),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade900,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
