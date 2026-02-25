import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:drift/drift.dart' as drift;
import '../../../core/theme/app_theme.dart';
import '../../../core/di/providers.dart';
import '../../../data/services/statement_parser.dart';
import '../../../data/database/app_database.dart';

class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({super.key});
  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  List<ParsedTransaction>? _parsed;
  bool _isProcessing = false;
  int? _targetAccountId;
  String _fileName = '';

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'pdf'],
    );
    if (result == null || result.files.single.path == null) return;

    final path = result.files.single.path!;
    _fileName = result.files.single.name;
    setState(() => _isProcessing = true);

    final parser = ref.read(statementParserProvider);
    List<ParsedTransaction> txns;
    if (path.endsWith('.csv')) {
      txns = await parser.parseCSV(path);
    } else {
      txns = await parser.parsePDF(path);
    }

    setState(() { _parsed = txns; _isProcessing = false; });
  }

  Future<void> _importAll() async {
    if (_parsed == null || _targetAccountId == null) return;
    final db = ref.read(databaseProvider);
    final cats = await db.select(db.categories).get();

    for (final t in _parsed!) {
      int? catId;
      if (t.suggestedCategory != null) {
        final match = cats.where((c) => c.name == t.suggestedCategory);
        if (match.isNotEmpty) catId = match.first.id;
      }
      await db.transactionDao.insertTransaction(TransactionsCompanion(
        accountId: drift.Value(_targetAccountId!),
        categoryId: catId != null ? drift.Value(catId) : const drift.Value.absent(),
        amount: drift.Value(t.amount),
        type: drift.Value(t.type),
        merchant: drift.Value(t.merchant),
        description: t.description != null ? drift.Value(t.description!) : const drift.Value.absent(),
        date: drift.Value(t.date),
      ));
    }
    await db.accountDao.recalculateBalance(_targetAccountId!);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_parsed!.length} transactions imported!'), backgroundColor: AppTheme.accentGreen));
      setState(() => _parsed = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Import Statement')),
      body: ListView(padding: const EdgeInsets.all(AppTheme.spacingMd), children: [
        // File picker
        GestureDetector(onTap: _pickFile,
          child: Container(height: 140, decoration: AppTheme.glassDecoration(opacity: 0.06),
            child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(_isProcessing ? Icons.hourglass_top : Icons.upload_file, size: 40, color: AppTheme.primaryColor),
              const SizedBox(height: 12),
              Text(_isProcessing ? 'Processing...' : 'Tap to select CSV or PDF',
                style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary)),
              if (_fileName.isNotEmpty) Text(_fileName, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
            ])))),
        const SizedBox(height: AppTheme.spacingMd),

        // Account selector
        accounts.when(
          data: (accs) => Container(padding: const EdgeInsets.all(AppTheme.spacingMd),
            decoration: AppTheme.glassDecoration(opacity: 0.06),
            child: DropdownButtonFormField<int>(value: _targetAccountId,
              decoration: const InputDecoration(labelText: 'Import to Account', border: InputBorder.none),
              dropdownColor: AppTheme.cardDarkElevated,
              items: accs.map((a) => DropdownMenuItem(value: a.id, child: Text('${a.name} (${a.bankName})'))).toList(),
              onChanged: (v) => setState(() => _targetAccountId = v))),
          loading: () => const LinearProgressIndicator(),
          error: (_, __) => const SizedBox.shrink(),
        ),
        const SizedBox(height: AppTheme.spacingLg),

        // Parsed results
        if (_parsed != null) ...[
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('${_parsed!.length} transactions found', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
            ElevatedButton.icon(onPressed: _targetAccountId != null ? _importAll : null,
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Import All'),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white)),
          ]),
          const SizedBox(height: 12),
          ..._parsed!.take(20).map((t) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: AppTheme.glassDecoration(opacity: 0.05),
            child: Row(children: [
              Container(width: 36, height: 36, decoration: BoxDecoration(
                color: (t.type == 'expense' ? AppTheme.expenseRed : AppTheme.incomeGreen).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8)),
                child: Icon(t.type == 'expense' ? Icons.arrow_upward : Icons.arrow_downward,
                  color: t.type == 'expense' ? AppTheme.expenseRed : AppTheme.incomeGreen, size: 18)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.merchant, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${t.suggestedCategory ?? 'Uncategorized'} • ${t.date.day}/${t.date.month}/${t.date.year}',
                  style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
              ])),
              Text('₹${t.amount.toStringAsFixed(0)}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700,
                color: t.type == 'expense' ? AppTheme.expenseRed : AppTheme.incomeGreen)),
            ]))),
        ],
        const SizedBox(height: 80),
      ]),
    );
  }
}
