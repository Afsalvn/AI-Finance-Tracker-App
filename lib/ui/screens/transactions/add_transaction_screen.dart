import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' as drift;
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/di/providers.dart';
import '../../../data/database/app_database.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({super.key});

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _type = 'expense';
  int? _selectedAccountId;
  int? _selectedCategoryId;
  DateTime _selectedDate = DateTime.now();

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _saveTransaction() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an account')),
      );
      return;
    }

    final db = ref.read(databaseProvider);
    final amount = double.parse(_amountController.text.trim());

    await db.transactionDao.insertTransaction(TransactionsCompanion(
      accountId: drift.Value(_selectedAccountId!),
      categoryId: _selectedCategoryId != null
          ? drift.Value(_selectedCategoryId!)
          : const drift.Value.absent(),
      amount: drift.Value(amount),
      type: drift.Value(_type),
      merchant: _merchantController.text.isNotEmpty
          ? drift.Value(_merchantController.text.trim())
          : const drift.Value.absent(),
      description: _descriptionController.text.isNotEmpty
          ? drift.Value(_descriptionController.text.trim())
          : const drift.Value.absent(),
      date: drift.Value(_selectedDate),
    ));

    // Update account balance
    final currentAccount =
        await db.accountDao.getAccountById(_selectedAccountId!);
    final newBalance = _type == 'income'
        ? currentAccount.balance + amount
        : currentAccount.balance - amount;
    await db.accountDao.updateBalance(_selectedAccountId!, newBalance);

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_type == 'income' ? 'Income' : 'Expense'} of ₹${amount.toStringAsFixed(2)} added!',
          ),
          backgroundColor: _type == 'income'
              ? AppTheme.incomeGreen
              : AppTheme.primaryColor,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Transaction'),
        actions: [
          TextButton(
            onPressed: _saveTransaction,
            child: const Text(
              'Save',
              style: TextStyle(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppTheme.spacingMd),
          children: [
            // ── Type Selector ──
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.cardDark,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              child: Row(
                children: [
                  _buildTypeChip('expense', 'Expense', Icons.arrow_upward,
                      AppTheme.expenseRed),
                  _buildTypeChip('income', 'Income', Icons.arrow_downward,
                      AppTheme.incomeGreen),
                  _buildTypeChip('transfer', 'Transfer', Icons.swap_horiz,
                      AppTheme.accentColor),
                ],
              ),
            ),
            const SizedBox(height: AppTheme.spacingLg),

            // ── Amount ──
            TextFormField(
              controller: _amountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                hintText: '0.00',
                hintStyle: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textMuted.withValues(alpha: 0.3),
                ),
                prefixText: '₹ ',
                prefixStyle: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primaryColor,
                ),
                border: InputBorder.none,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Enter amount';
                if (double.tryParse(value) == null) return 'Invalid amount';
                return null;
              },
            ),
            const SizedBox(height: AppTheme.spacingLg),

            // ── Account Picker ──
            accountsAsync.when(
              data: (accounts) => _buildDropdownCard(
                icon: Icons.account_balance,
                label: 'Account',
                child: DropdownButtonFormField<int>(
                  value: _selectedAccountId,
                  decoration:
                      const InputDecoration(border: InputBorder.none),
                  dropdownColor: AppTheme.cardDarkElevated,
                  items: accounts.map((a) {
                    return DropdownMenuItem(
                      value: a.id,
                      child: Text('${a.name} (${a.bankName})'),
                    );
                  }).toList(),
                  onChanged: (val) =>
                      setState(() => _selectedAccountId = val),
                  hint: const Text('Select Account'),
                ),
              ),
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const Text('Error loading accounts'),
            ),
            const SizedBox(height: AppTheme.spacingMd),

            // ── Category Picker ──
            FutureBuilder<List<Category>>(
              future: ref
                  .read(databaseProvider)
                  .select(ref.read(databaseProvider).categories)
                  .get(),
              builder: (context, snapshot) {
                final categories = snapshot.data ?? [];
                return _buildDropdownCard(
                  icon: Icons.category,
                  label: 'Category',
                  child: DropdownButtonFormField<int>(
                    value: _selectedCategoryId,
                    decoration:
                        const InputDecoration(border: InputBorder.none),
                    dropdownColor: AppTheme.cardDarkElevated,
                    items: categories.map((c) {
                      return DropdownMenuItem(
                        value: c.id,
                        child: Text(c.name),
                      );
                    }).toList(),
                    onChanged: (val) =>
                        setState(() => _selectedCategoryId = val),
                    hint: const Text('Select Category'),
                  ),
                );
              },
            ),
            const SizedBox(height: AppTheme.spacingMd),

            // ── Merchant ──
            _buildDropdownCard(
              icon: Icons.store,
              label: 'Merchant',
              child: TextFormField(
                controller: _merchantController,
                decoration: const InputDecoration(
                  hintText: 'e.g. Starbucks',
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: AppTheme.spacingMd),

            // ── Date Picker ──
            _buildDropdownCard(
              icon: Icons.calendar_today,
              label: 'Date',
              child: InkWell(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (date != null) {
                    setState(() => _selectedDate = date);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    DateFormat('EEEE, MMM d, yyyy').format(_selectedDate),
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.spacingMd),

            // ── Description ──
            _buildDropdownCard(
              icon: Icons.notes,
              label: 'Notes',
              child: TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Add a note...',
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: AppTheme.spacingXl),

            // ── Save Button ──
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _saveTransaction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(AppTheme.radiusMd),
                  ),
                  elevation: 8,
                  shadowColor:
                      AppTheme.primaryColor.withValues(alpha: 0.4),
                ),
                child: const Text(
                  'Add Transaction',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeChip(
      String type, String label, IconData icon, Color color) {
    final isSelected = _type == type;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _type = type),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            border: isSelected
                ? Border.all(color: color.withValues(alpha: 0.4))
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 16,
                  color: isSelected ? color : AppTheme.textMuted),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: isSelected ? color : AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDropdownCard({
    required IconData icon,
    required String label,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spacingMd,
        vertical: 4,
      ),
      decoration: AppTheme.glassDecoration(opacity: 0.06),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppTheme.textMuted),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textMuted,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          child,
        ],
      ),
    );
  }
}
