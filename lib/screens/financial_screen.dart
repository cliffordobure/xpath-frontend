import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../widgets/app_drawer.dart';
import '../providers/database_provider.dart';
import '../providers/auth_provider.dart';

class FinancialScreen extends StatefulWidget {
  const FinancialScreen({super.key});

  @override
  State<FinancialScreen> createState() => _FinancialScreenState();
}

class _FinancialScreenState extends State<FinancialScreen> {
  Map<String, dynamic>? _selectedOrder;
  final TextEditingController _amountController = TextEditingController();
  String _paymentMethod = 'cash';
  String _insuranceProvider = '';
  String _insurancePolicy = '';
  bool _isProcessing = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Financial Control'),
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
            onPressed: () => _showPaymentHistory(context),
            tooltip: 'Payment History',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Row(
        children: [
          // Left Panel - Orders List
          Expanded(
            flex: 2,
            child: _OrdersListPanel(
              onOrderSelected: (order) {
                setState(() {
                  _selectedOrder = order;
                  _amountController.clear();
                  _paymentMethod = 'cash';
                  _insuranceProvider = '';
                  _insurancePolicy = '';
                });
              },
              selectedOrder: _selectedOrder,
            ),
          ),
          const SizedBox(width: 1),
          // Right Panel - Payment Processing
          Expanded(
            flex: 3,
            child: _selectedOrder == null
                ? _NoSelectionView()
                : _PaymentPanel(
                    order: _selectedOrder!,
                    amountController: _amountController,
                    paymentMethod: _paymentMethod,
                    insuranceProvider: _insuranceProvider,
                    insurancePolicy: _insurancePolicy,
                    isProcessing: _isProcessing,
                    onPaymentMethodChanged: (value) => setState(() => _paymentMethod = value),
                    onInsuranceProviderChanged: (value) => setState(() => _insuranceProvider = value),
                    onInsurancePolicyChanged: (value) => setState(() => _insurancePolicy = value),
                    onProcessPayment: _processPayment,
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _processPayment() async {
    if (_selectedOrder == null || _amountController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter payment amount')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final user = context.read<AuthProvider>().user!;
      final dbProvider = context.read<DatabaseProvider>();
      final amount = double.parse(_amountController.text);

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

      // Create financial transaction
      await dbProvider.db.insert('financial_transactions', {
        'order_id': orderId,
        'transaction_type': 'payment',
        'payment_method': _paymentMethod,
        'amount': amount,
        'currency': 'KES',
        'insurance_provider': _paymentMethod == 'insurance' ? _insuranceProvider : null,
        'insurance_policy_number': _paymentMethod == 'insurance' ? _insurancePolicy : null,
        'created_by': userId,
        'transaction_date': DateTime.now().toIso8601String(),
      });

      // Get financial summary
      final summary = await dbProvider.db.rawQuery(
        '''SELECT 
          SUM(CASE WHEN transaction_type = 'payment' THEN amount ELSE 0 END) as total_paid,
          SUM(CASE WHEN transaction_type = 'refund' THEN amount ELSE 0 END) as total_refunded
         FROM financial_transactions
         WHERE order_id = ?''',
        [orderId],
      );

      // Handle both int and double from SQLite
      final totalPaidValue = summary.first['total_paid'];
      final totalPaid = totalPaidValue != null
          ? (totalPaidValue is double
              ? totalPaidValue
              : (totalPaidValue is int
                  ? totalPaidValue.toDouble()
                  : double.tryParse(totalPaidValue.toString()) ?? 0.0))
          : 0.0;
      // TODO: Get order total cost from order or configuration
      // For now, if payment > 0, clear the order
      if (totalPaid > 0) {
        await dbProvider.updateOrderStatus(
          orderId,
          'financially_cleared',
          userId,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Payment processed successfully'),
            backgroundColor: Colors.green,
            action: SnackBarAction(
              label: 'OK',
              textColor: Colors.white,
              onPressed: () {},
            ),
          ),
        );

        setState(() {
          _selectedOrder = null;
          _amountController.clear();
          _paymentMethod = 'cash';
          _insuranceProvider = '';
          _insurancePolicy = '';
        });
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

  void _showPaymentHistory(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Payment History'),
        content: const SizedBox(
          width: 400,
          child: Text('Payment history feature coming soon'),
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

class _OrdersListPanel extends StatelessWidget {
  final Function(Map<String, dynamic>) onOrderSelected;
  final Map<String, dynamic>? selectedOrder;

  const _OrdersListPanel({
    required this.onOrderSelected,
    required this.selectedOrder,
  });

  Future<List<Map<String, dynamic>>> _fetchOrdersOnHold(BuildContext context) async {
    final dbProvider = context.read<DatabaseProvider>();
    // Fetch orders with status 'order_created' OR 'financial_hold'
    return await dbProvider.db.rawQuery(
      '''SELECT o.*, p.first_name, p.last_name, p.patient_id as patient_identifier
         FROM orders o
         LEFT JOIN patients p ON o.patient_id = p.id
         WHERE o.status IN ('order_created', 'financial_hold')
         ORDER BY o.order_date DESC
         LIMIT 100''',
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
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.payment, color: Colors.blue.shade700),
                const SizedBox(width: 12),
                const Text(
                  'Orders on Financial Hold',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1a202c),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _fetchOrdersOnHold(context),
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
                        Icon(
                          Icons.check_circle_outline,
                          size: 64,
                          color: Colors.green.shade300,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No orders on financial hold',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    final isSelected = selectedOrder?['id'] == order['id'];

                    return InkWell(
                      onTap: () => onOrderSelected(order),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.blue.shade50 : Colors.white,
                          border: Border(
                            left: BorderSide(
                              color: isSelected ? Colors.blue.shade700 : Colors.transparent,
                              width: 4,
                            ),
                            bottom: BorderSide(color: Colors.grey.shade200),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    order['order_number']?.toString() ?? 'N/A',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected ? Colors.blue.shade900 : const Color(0xFF1a202c),
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'HOLD',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.red.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${order['first_name'] ?? ''} ${order['last_name'] ?? ''}'.trim(),
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              order['test_type']?.toString() ?? 'N/A',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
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

class _PaymentPanel extends StatelessWidget {
  final Map<String, dynamic> order;
  final TextEditingController amountController;
  final String paymentMethod;
  final String insuranceProvider;
  final String insurancePolicy;
  final bool isProcessing;
  final Function(String) onPaymentMethodChanged;
  final Function(String) onInsuranceProviderChanged;
  final Function(String) onInsurancePolicyChanged;
  final VoidCallback onProcessPayment;

  const _PaymentPanel({
    required this.order,
    required this.amountController,
    required this.paymentMethod,
    required this.insuranceProvider,
    required this.insurancePolicy,
    required this.isProcessing,
    required this.onPaymentMethodChanged,
    required this.onInsuranceProviderChanged,
    required this.onInsurancePolicyChanged,
    required this.onProcessPayment,
  });

  @override
  Widget build(BuildContext context) {
    // Safely convert order ID to int
    final orderIdValue = order['id'];
    final orderId = orderIdValue is int
        ? orderIdValue
        : (orderIdValue is String
            ? int.tryParse(orderIdValue) ?? 0
            : int.tryParse(orderIdValue.toString()) ?? 0);
    
    return Container(
      color: const Color(0xFFF5F7FA),
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: context.read<DatabaseProvider>().db.rawQuery(
          '''SELECT 
            SUM(CASE WHEN transaction_type = 'payment' THEN amount ELSE 0 END) as total_paid,
            SUM(CASE WHEN transaction_type = 'refund' THEN amount ELSE 0 END) as total_refunded,
            COUNT(*) as transaction_count
           FROM financial_transactions
           WHERE order_id = ?''',
          [orderId],
        ),
        builder: (context, snapshot) {
          final summary = snapshot.data?.first ?? {};
          
          // Handle both int and double from SQLite
          final totalPaidValue = summary['total_paid'];
          final totalPaid = totalPaidValue != null
              ? (totalPaidValue is double
                  ? totalPaidValue
                  : (totalPaidValue is int
                      ? totalPaidValue.toDouble()
                      : double.tryParse(totalPaidValue.toString()) ?? 0.0))
              : 0.0;
          
          final totalRefundedValue = summary['total_refunded'];
          final totalRefunded = totalRefundedValue != null
              ? (totalRefundedValue is double
                  ? totalRefundedValue
                  : (totalRefundedValue is int
                      ? totalRefundedValue.toDouble()
                      : double.tryParse(totalRefundedValue.toString()) ?? 0.0))
              : 0.0;
          
          final transactionCountValue = summary['transaction_count'];
          final transactionCount = transactionCountValue != null
              ? (transactionCountValue is int
                  ? transactionCountValue
                  : (transactionCountValue is double
                      ? transactionCountValue.toInt()
                      : int.tryParse(transactionCountValue.toString()) ?? 0))
              : 0;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Order Info Card
                _OrderInfoCard(order: order),
                const SizedBox(height: 24),

                // Financial Summary
                _FinancialSummaryCard(
                  totalPaid: totalPaid,
                  totalRefunded: totalRefunded,
                  transactionCount: transactionCount,
                ),
                const SizedBox(height: 24),

                // Payment Form
                _PaymentFormCard(
                  amountController: amountController,
                  paymentMethod: paymentMethod,
                  insuranceProvider: insuranceProvider,
                  insurancePolicy: insurancePolicy,
                  onPaymentMethodChanged: onPaymentMethodChanged,
                  onInsuranceProviderChanged: onInsuranceProviderChanged,
                  onInsurancePolicyChanged: onInsurancePolicyChanged,
                  onProcessPayment: onProcessPayment,
                  isProcessing: isProcessing,
                ),
              ],
            ),
          );
        },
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
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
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

class _FinancialSummaryCard extends StatelessWidget {
  final double totalPaid;
  final double totalRefunded;
  final int transactionCount;

  const _FinancialSummaryCard({
    required this.totalPaid,
    required this.totalRefunded,
    required this.transactionCount,
  });

  @override
  Widget build(BuildContext context) {
    final netAmount = totalPaid - totalRefunded;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.green.shade50,
            Colors.blue.shade50,
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_balance_wallet, color: Colors.blue.shade700),
              const SizedBox(width: 8),
              const Text(
                'Financial Summary',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1a202c),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _SummaryItem(
                label: 'Total Paid',
                value: 'KES ${totalPaid.toStringAsFixed(2)}',
                color: Colors.green.shade700,
              ),
              _SummaryItem(
                label: 'Refunded',
                value: 'KES ${totalRefunded.toStringAsFixed(2)}',
                color: Colors.red.shade700,
              ),
              _SummaryItem(
                label: 'Net Amount',
                value: 'KES ${netAmount.toStringAsFixed(2)}',
                color: Colors.blue.shade700,
              ),
              _SummaryItem(
                label: 'Transactions',
                value: transactionCount.toString(),
                color: Colors.orange.shade700,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryItem({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}

class _PaymentFormCard extends StatelessWidget {
  final TextEditingController amountController;
  final String paymentMethod;
  final String insuranceProvider;
  final String insurancePolicy;
  final Function(String) onPaymentMethodChanged;
  final Function(String) onInsuranceProviderChanged;
  final Function(String) onInsurancePolicyChanged;
  final VoidCallback onProcessPayment;
  final bool isProcessing;

  const _PaymentFormCard({
    required this.amountController,
    required this.paymentMethod,
    required this.insuranceProvider,
    required this.insurancePolicy,
    required this.onPaymentMethodChanged,
    required this.onInsuranceProviderChanged,
    required this.onInsurancePolicyChanged,
    required this.onProcessPayment,
    required this.isProcessing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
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
              Icon(Icons.payment, color: Colors.blue.shade700),
              const SizedBox(width: 8),
              const Text(
                'Process Payment',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1a202c),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          // Payment Method
          _FormField(
            label: 'Payment Method *',
            child: DropdownButtonFormField<String>(
              value: paymentMethod,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('Cash')),
                DropdownMenuItem(value: 'm_pesa', child: Text('M-Pesa')),
                DropdownMenuItem(value: 'card', child: Text('Card')),
                DropdownMenuItem(value: 'insurance', child: Text('Insurance')),
                DropdownMenuItem(value: 'other', child: Text('Other')),
              ],
              onChanged: (value) => onPaymentMethodChanged(value!),
            ),
          ),
          const SizedBox(height: 16),

          // Insurance Fields (conditional)
          if (paymentMethod == 'insurance') ...[
            _FormField(
              label: 'Insurance Provider',
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'e.g., NHIF, AAR, etc.',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onChanged: onInsuranceProviderChanged,
              ),
            ),
            const SizedBox(height: 16),
            _FormField(
              label: 'Policy Number',
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Enter policy number',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                onChanged: onInsurancePolicyChanged,
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Amount
          _FormField(
            label: 'Amount (KES) *',
            child: TextField(
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: '0.00',
                prefixText: 'KES ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Process Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: isProcessing ? null : onProcessPayment,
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
                        Icon(Icons.check_circle_outline),
                        SizedBox(width: 8),
                        Text(
                          'Process Payment',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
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

class _NoSelectionView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF5F7FA),
      child: Center(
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
                Icons.payment_outlined,
                size: 64,
                color: Colors.blue.shade300,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Select an order to process payment',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1a202c),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Choose an order from the list on the left',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
