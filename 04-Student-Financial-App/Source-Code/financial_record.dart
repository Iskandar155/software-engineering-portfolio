import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:math' as math;

class FinancialRecord {
  final String id;
  final String title;
  final double amount;
  final bool isIncome;
  final DateTime timestamp;
  final String category;

  const FinancialRecord({
    required this.id,
    required this.title,
    required this.amount,
    required this.isIncome,
    required this.timestamp,
    required this.category,
  });
}

class FinancialRecordPage extends StatefulWidget {
  const FinancialRecordPage({super.key});

  @override
  State<FinancialRecordPage> createState() => _FinancialRecordPageState();
}

class _FinancialRecordPageState extends State<FinancialRecordPage> {
  final SupabaseClient _supabase = Supabase.instance.client;

  List<FinancialRecord> _repository = [];
  bool _isLoading = true;
  String? _errorMessage;

  int _selectedFilterIndex = 0;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _fetchSupabaseDataPipeline();
  }

  Future<void> _fetchSupabaseDataPipeline() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final String? userId = _supabase.auth.currentUser?.id;

      if (userId == null) {
        throw Exception("No authenticated user session located.");
      }

      final responses = await Future.wait<List<dynamic>>([
        _supabase
            .from('income')
            .select()
            .eq('user_id', userId)
            .order('date', ascending: false),
        _supabase
            .from('expenses')
            .select()
            .eq('user_id', userId)
            .order('date', ascending: false),
      ]);

      final List<dynamic> incomeRawData = responses[0];
      final List<dynamic> expenseRawData = responses[1];
      final List<FinancialRecord> resolvedRecords = [];

      for (var element in incomeRawData) {
        resolvedRecords.add(
          FinancialRecord(
            id: (element['id'] ?? '').toString(),
            title: (element['source'] ?? 'Income source').toString(),
            amount: double.tryParse(element['amount'].toString()) ?? 0.0,
            isIncome: true,
            category: (element['category'] ?? 'Job').toString(),
            timestamp:
                DateTime.tryParse(element['date']?.toString() ?? '') ??
                DateTime.now(),
          ),
        );
      }

      for (var element in expenseRawData) {
        resolvedRecords.add(
          FinancialRecord(
            id: (element['id'] ?? '').toString(),
            title: (element['title'] ?? 'Expense item').toString(),
            amount: double.tryParse(element['amount'].toString()) ?? 0.0,
            isIncome: false,
            category: (element['category'] ?? 'General').toString(),
            timestamp:
                DateTime.tryParse(element['date']?.toString() ?? '') ??
                DateTime.now(),
          ),
        );
      }

      resolvedRecords.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      if (mounted) {
        setState(() {
          _repository = resolvedRecords;
          _isLoading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage =
              "Failed to sync database records. Pull down to try again.";
          _isLoading = false;
        });
      }
    }
  }

  double get _aggregateIncome => _allCurrentMonthRecords
      .where((item) => item.isIncome)
      .fold(0.0, (sum, item) => sum + item.amount);

  double get _aggregateExpenses => _allCurrentMonthRecords
      .where((item) => !item.isIncome)
      .fold(0.0, (sum, item) => sum + item.amount);

  double get _netSpread => _aggregateIncome - _aggregateExpenses;

  List<FinancialRecord> get _allCurrentMonthRecords {
    return _repository.where((record) {
      return record.timestamp.year == _selectedDate.year &&
          record.timestamp.month == _selectedDate.month;
    }).toList();
  }

  List<FinancialRecord> get _filteredRecords {
    final currentMonth = _allCurrentMonthRecords;
    if (_selectedFilterIndex == 1)
      return currentMonth.where((r) => r.isIncome).toList();
    if (_selectedFilterIndex == 2)
      return currentMonth.where((r) => !r.isIncome).toList();
    return currentMonth;
  }

  Color _getRandomColorForIndex(int index) {
    final List<Color> baseColors = [
      Colors.blue.shade600,
      Colors.orange.shade600,
      Colors.purple.shade600,
      Colors.teal.shade600,
      Colors.amber.shade700,
      Colors.cyan.shade600,
    ];
    return baseColors[index % baseColors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Financial Records',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF1E3A8A),
        centerTitle: true,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _fetchSupabaseDataPipeline,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
            ? ListView(
                children: [
                  const SizedBox(height: 200),
                  Center(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              )
            : SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildMonthSelectorBanner(),
                      const SizedBox(height: 12),
                      _buildDynamicPieChartCard(),
                      const SizedBox(height: 20),
                      const Text(
                        'Transaction History',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E3A8A),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildSegmentedFilterBar(),
                      const SizedBox(height: 12),
                      _buildFilteredListStream(),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildMonthSelectorBanner() {
    final List<String> months = [
      "January",
      "February",
      "March",
      "April",
      "May",
      "June",
      "July",
      "August",
      "September",
      "October",
      "November",
      "December",
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E3A8A).withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: Color(0xFF1E3A8A),
            ),
            onPressed: () => setState(
              () => _selectedDate = DateTime(
                _selectedDate.year,
                _selectedDate.month - 1,
              ),
            ),
          ),
          Text(
            "${months[_selectedDate.month - 1]} ${_selectedDate.year}",
            style: const TextStyle(
              color: Color(0xFF1E3A8A),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          IconButton(
            icon: const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 18,
              color: Color(0xFF1E3A8A),
            ),
            onPressed: () => setState(
              () => _selectedDate = DateTime(
                _selectedDate.year,
                _selectedDate.month + 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDynamicPieChartCard() {
    final activeRecords = _filteredRecords;

    Map<String, double> targetDistribution = {};
    double distributionSum = 0;
    for (var r in activeRecords) {
      targetDistribution[r.category] =
          (targetDistribution[r.category] ?? 0) + r.amount;
      distributionSum += r.amount;
    }

    return Card(
      color: Colors.white,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        child: Column(
          children: [
            _selectedFilterIndex == 0
                ? Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 100,
                            height: 100,
                            child: CustomPaint(
                              painter: ConfigurablePieChartPainter(
                                isMacroMode: true,
                                income: _aggregateIncome,
                                expenses: _aggregateExpenses,
                                slices: const [],
                                colors: const [],
                              ),
                            ),
                          ),
                          const SizedBox(width: 24),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSimpleDotLegendItem("Income", Colors.green),
                              const SizedBox(height: 8),
                              _buildSimpleDotLegendItem(
                                "Expenses",
                                Colors.red.shade600,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  )
                : Row(
                    children: [
                      SizedBox(
                        width: 100,
                        height: 100,
                        child: CustomPaint(
                          painter: ConfigurablePieChartPainter(
                            isMacroMode: false,
                            income: 0,
                            expenses: 0,
                            slices: targetDistribution.values.toList(),
                            colors: List.generate(
                              targetDistribution.length,
                              (i) => _getRandomColorForIndex(i),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: targetDistribution.isEmpty
                            ? const Text("No records recorded")
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: targetDistribution.entries.map((e) {
                                  final idx = targetDistribution.keys
                                      .toList()
                                      .indexOf(e.key);
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 4.0),
                                    child: _buildDetailedLineLegendItem(
                                      e.key,
                                      _getRandomColorForIndex(idx),
                                      e.value,
                                      distributionSum,
                                    ),
                                  );
                                }).toList(),
                              ),
                      ),
                    ],
                  ),
            const SizedBox(height: 24),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                _selectedFilterIndex == 0
                    ? 'Net Balance'
                    : _selectedFilterIndex == 1
                    ? 'Total Income'
                    : 'Total Expenses',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              trailing: Text(
                _selectedFilterIndex == 0
                    ? "RM ${_netSpread.toStringAsFixed(2)}"
                    : "RM ${distributionSum.toStringAsFixed(2)}",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: _selectedFilterIndex == 0
                      ? (_netSpread >= 0 ? Colors.green : Colors.red[700])
                      : (_selectedFilterIndex == 1
                            ? Colors.green
                            : Colors.red[700]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleDotLegendItem(String title, Color color) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildDetailedLineLegendItem(
    String label,
    Color col,
    double val,
    double total,
  ) {
    final double pct = total > 0 ? (val / total) * 100 : 0.0;
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: col, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            "$label (${pct.toStringAsFixed(1)}%)",
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSegmentedFilterBar() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          _buildFilterButton('All', 0),
          _buildFilterButton('Income', 1),
          _buildFilterButton('Expenses', 2),
        ],
      ),
    );
  }

  Widget _buildFilterButton(String text, int targetIndex) {
    final bool isSelected = _selectedFilterIndex == targetIndex;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilterIndex = targetIndex),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected
                    ? const Color(0xFF1E3A8A)
                    : const Color(0xFF64748B),
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilteredListStream() {
    final list = _filteredRecords;
    if (list.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 30),
        child: Center(
          child: Text(
            'No transactions found.',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final item = list[index];
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFF1F5F9)),
          ),
          child: ListTile(
            leading: CircleAvatar(
              radius: 16,
              backgroundColor: item.isIncome
                  ? const Color(0xFFDCFCE7)
                  : const Color(0xFFFEE2E2),
              child: Icon(
                item.isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                color: item.isIncome ? Colors.green : Colors.red,
              ),
            ),
            title: Text(
              item.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Text(
              '${item.timestamp.day}/${item.timestamp.month} • ${item.category}',
              style: const TextStyle(fontSize: 11),
            ),
            trailing: Text(
              '${item.isIncome ? '+' : '-'}RM${item.amount.toStringAsFixed(2)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: item.isIncome ? Colors.green[700] : Colors.red[700],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ConfigurablePieChartPainter extends CustomPainter {
  final bool isMacroMode;
  final double income;
  final double expenses;
  final List<double> slices;
  final List<Color> colors;

  ConfigurablePieChartPainter({
    required this.isMacroMode,
    required this.income,
    required this.expenses,
    required this.slices,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.min(size.width / 2, size.height / 2);
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    if (isMacroMode) {
      final double total = income + expenses;
      if (total == 0) {
        canvas.drawCircle(
          center,
          radius,
          Paint()..color = Colors.grey.shade300,
        );
        return;
      }
      final double incomeAngle = (income / total) * 2 * math.pi;
      final double expenseAngle = (expenses / total) * 2 * math.pi;

      canvas.drawArc(
        rect,
        -math.pi / 2,
        incomeAngle,
        true,
        Paint()..color = Colors.green.shade600,
      );
      canvas.drawArc(
        rect,
        (-math.pi / 2) + incomeAngle,
        expenseAngle,
        true,
        Paint()..color = Colors.red.shade600,
      );
    } else {
      final double total = slices.fold(0.0, (sum, val) => sum + val);
      if (total == 0 || slices.isEmpty) {
        canvas.drawCircle(
          center,
          radius,
          Paint()..color = Colors.grey.shade300,
        );
      } else {
        double startAngle = -math.pi / 2;
        for (int i = 0; i < slices.length; i++) {
          final double sweepAngle = (slices[i] / total) * 2 * math.pi;
          canvas.drawArc(
            rect,
            startAngle,
            sweepAngle,
            true,
            Paint()..color = colors[i],
          );
          startAngle += sweepAngle;
        }
      }
    }

    canvas.drawCircle(center, radius * 0.65, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}