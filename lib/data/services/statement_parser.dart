import 'dart:io';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// A parsed transaction from a bank statement.
class ParsedTransaction {
  final DateTime date;
  final String merchant;
  final double amount;
  final String type; // 'income' or 'expense'
  final String? suggestedCategory;
  final String? description;

  ParsedTransaction({
    required this.date,
    required this.merchant,
    required this.amount,
    required this.type,
    this.suggestedCategory,
    this.description,
  });

  @override
  String toString() =>
      'ParsedTransaction($date, $merchant, $amount, $type, $suggestedCategory)';
}

/// Service to parse bank statements from CSV and PDF files.
class StatementParserService {
  /// Category keywords for auto-categorization.
  static const Map<String, List<String>> _categoryKeywords = {
    'Coffee': ['starbucks', 'coffee', 'cafe', 'costa', 'barista', 'ccd', 'blue tokai'],
    'Food & Dining': ['swiggy', 'zomato', 'restaurant', 'food', 'dining', 'uber eats', 'dominos', 'mcdonalds', 'kfc', 'pizza'],
    'Groceries': ['bigbasket', 'grocery', 'supermarket', 'dmart', 'reliance fresh', 'blinkit', 'zepto', 'instamart'],
    'Transport': ['uber', 'ola', 'rapido', 'metro', 'fuel', 'petrol', 'diesel', 'parking', 'irctc', 'railway'],
    'Shopping': ['amazon', 'flipkart', 'myntra', 'ajio', 'shopping', 'mall', 'retail'],
    'Bills & Utilities': ['electricity', 'water', 'gas', 'internet', 'broadband', 'jio', 'airtel', 'vi ', 'recharge', 'bill pay'],
    'Entertainment': ['netflix', 'hotstar', 'prime video', 'spotify', 'movie', 'cinema', 'pvr', 'inox', 'gaming'],
    'Healthcare': ['pharmacy', 'hospital', 'doctor', 'medical', 'apollo', 'medplus', 'health'],
    'Education': ['course', 'udemy', 'coursera', 'book', 'tuition', 'school', 'college'],
    'Salary': ['salary', 'payroll', 'stipend', 'wage'],
    'Transfer': ['transfer', 'neft', 'rtgs', 'imps', 'upi'],
  };

  /// Parse a CSV bank statement file.
  Future<List<ParsedTransaction>> parseCSV(String filePath) async {
    final file = File(filePath);
    final contents = await file.readAsString();
    final rows = const CsvToListConverter().convert(contents, eol: '\n');

    if (rows.isEmpty) return [];

    // Try to detect header row and column positions
    final header = rows.first.map((e) => e.toString().toLowerCase()).toList();
    final dateCol = _findColumn(header, ['date', 'transaction date', 'txn date', 'value date']);
    final descCol = _findColumn(header, ['description', 'narration', 'particulars', 'details', 'merchant']);
    final amountCol = _findColumn(header, ['amount', 'txn amount', 'transaction amount']);
    final debitCol = _findColumn(header, ['debit', 'withdrawal', 'dr']);
    final creditCol = _findColumn(header, ['credit', 'deposit', 'cr']);

    final transactions = <ParsedTransaction>[];

    for (int i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty) continue;

      try {
        // Parse date
        final dateStr = dateCol >= 0 ? row[dateCol].toString().trim() : '';
        final date = _parseDate(dateStr);
        if (date == null) continue;

        // Parse description/merchant
        final desc = descCol >= 0 ? row[descCol].toString().trim() : '';

        // Parse amount
        double amount = 0;
        String type = 'expense';

        if (amountCol >= 0) {
          amount = _parseAmount(row[amountCol].toString());
          type = amount >= 0 ? 'income' : 'expense';
          amount = amount.abs();
        } else {
          // Separate debit/credit columns
          if (debitCol >= 0 && row[debitCol].toString().trim().isNotEmpty) {
            amount = _parseAmount(row[debitCol].toString());
            type = 'expense';
          } else if (creditCol >= 0 && row[creditCol].toString().trim().isNotEmpty) {
            amount = _parseAmount(row[creditCol].toString());
            type = 'income';
          }
        }

        if (amount == 0) continue;

        final merchant = _extractMerchant(desc);
        final category = _suggestCategory(desc);

        transactions.add(ParsedTransaction(
          date: date,
          merchant: merchant,
          amount: amount,
          type: type,
          suggestedCategory: category,
          description: desc,
        ));
      } catch (_) {
        // Skip malformed rows
        continue;
      }
    }

    return transactions;
  }

  /// Parse a PDF bank statement.
  Future<List<ParsedTransaction>> parsePDF(String filePath) async {
    final file = File(filePath);
    final bytes = await file.readAsBytes();
    final document = PdfDocument(inputBytes: bytes);

    final text = PdfTextExtractor(document).extractText();
    document.dispose();

    return _parseStatementText(text);
  }

  /// Parse extracted text from a PDF statement.
  List<ParsedTransaction> _parseStatementText(String text) {
    final transactions = <ParsedTransaction>[];
    final lines = text.split('\n');

    // Common pattern: Date Description Debit Credit Balance
    final dateAmountPattern = RegExp(
      r'(\d{1,2}[/\-]\d{1,2}[/\-]\d{2,4})\s+(.*?)\s+(\d{1,3}(?:,\d{3})*(?:\.\d{2})?)\s*(?:(Cr|Dr|CR|DR))?',
    );

    for (final line in lines) {
      final match = dateAmountPattern.firstMatch(line.trim());
      if (match == null) continue;

      try {
        final date = _parseDate(match.group(1)!);
        if (date == null) continue;

        final desc = match.group(2)?.trim() ?? '';
        final amount = _parseAmount(match.group(3)!);
        final typeIndicator = match.group(4)?.toUpperCase() ?? '';
        final type = typeIndicator == 'CR' ? 'income' : 'expense';

        if (amount == 0) continue;

        transactions.add(ParsedTransaction(
          date: date,
          merchant: _extractMerchant(desc),
          amount: amount,
          type: type,
          suggestedCategory: _suggestCategory(desc),
          description: desc,
        ));
      } catch (_) {
        continue;
      }
    }

    return transactions;
  }

  // ── Helpers ──

  int _findColumn(List<String> header, List<String> possibleNames) {
    for (int i = 0; i < header.length; i++) {
      for (final name in possibleNames) {
        if (header[i].contains(name)) return i;
      }
    }
    return -1;
  }

  DateTime? _parseDate(String dateStr) {
    final formats = [
      'dd/MM/yyyy', 'dd-MM-yyyy', 'MM/dd/yyyy', 'yyyy-MM-dd',
      'dd/MM/yy', 'dd-MM-yy', 'd/M/yyyy', 'd-M-yyyy',
    ];
    for (final fmt in formats) {
      try {
        return DateFormat(fmt).parseStrict(dateStr);
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  double _parseAmount(String amountStr) {
    final cleaned = amountStr
        .replaceAll(',', '')
        .replaceAll('₹', '')
        .replaceAll('INR', '')
        .replaceAll(' ', '')
        .trim();
    return double.tryParse(cleaned) ?? 0;
  }

  String _extractMerchant(String description) {
    // Take the first meaningful part of the description
    final parts = description.split(RegExp(r'[/\-|]'));
    final cleaned = parts.first.trim();
    return cleaned.length > 50 ? cleaned.substring(0, 50) : cleaned;
  }

  String? _suggestCategory(String description) {
    final lower = description.toLowerCase();
    for (final entry in _categoryKeywords.entries) {
      for (final keyword in entry.value) {
        if (lower.contains(keyword)) return entry.key;
      }
    }
    return null;
  }
}
