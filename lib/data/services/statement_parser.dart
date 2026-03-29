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

    // Date Pattern: matches 12-03-2023, 12/03/23, 12-Mar-2023, 12 Mar 2023, etc.
    final datePattern = RegExp(r'^(\d{1,2}[/\-\s](?:\d{1,2}|[A-Za-z]{3})[/\-\s]\d{2,4})');
    final amountPattern = RegExp(r'([\d,]+\.\d{2})');

    final rawEntries = <Map<String, dynamic>>[];

    for (final line in lines) {
      final trimmed = line.trim();
      final dateMatch = datePattern.firstMatch(trimmed);
      if (dateMatch == null) continue;

      final date = _parseDate(dateMatch.group(1)!);
      if (date == null) continue;

      // Extract all monetary amounts from the line
      final amountMatches = amountPattern.allMatches(trimmed).toList();
      if (amountMatches.isEmpty) continue;

      double amount = 0;
      double? balance;

      // If we see two amounts at the end, the last is balance, the previous is txn amount.
      if (amountMatches.length >= 2) {
         amount = _parseAmount(amountMatches[amountMatches.length - 2].group(1)!);
         balance = _parseAmount(amountMatches.last.group(1)!);
      } else {
         amount = _parseAmount(amountMatches.last.group(1)!);
      }
      
      if (amount == 0 && balance == null) {
        // Some statements have lines that are purely balance forwards
        continue; 
      }

      // Clean up description by stripping the matched date and amounts
      var desc = trimmed.substring(dateMatch.end).trim();
      for (final m in amountMatches) {
        desc = desc.replaceFirst(m.group(1)!, '');
      }
      desc = desc.replaceAll(RegExp(r'\b(Cr|Dr|CR|DR)\b'), '').trim();
      
      final valueDateMatch = datePattern.firstMatch(desc);
      if (valueDateMatch != null && valueDateMatch.start == 0) {
         desc = desc.substring(valueDateMatch.end).trim();
      }
      
      desc = desc.replaceAll(RegExp(r'\s+'), ' ').trim();

      rawEntries.add({
        'date': date,
        'desc': desc,
        'amount': amount,
        'balance': balance,
        'originalLine': trimmed,
      });
    }

    // Pass 2: determine income/expense using layout heuristics and running balance
    for (int i = 0; i < rawEntries.length; i++) {
        final entry = rawEntries[i];
        final double amount = entry['amount'];
        final double? balance = entry['balance'];
        
        if (amount == 0) continue;

        String type = '';
        final String descUpper = entry['desc'].toUpperCase();
        final String origLineUpper = entry['originalLine'].toUpperCase();
        
        // 1. Check for explicit Dr/Cr suffix
        if (origLineUpper.endsWith(' CR')) {
           type = 'income';
        } else if (origLineUpper.endsWith(' DR')) {
           type = 'expense';
        } 
        // 2. Check internal transaction markings
        else if (descUpper.contains(' CR/') || descUpper.contains('-CR') || 
                   descUpper.contains('BY TRANSFER') || descUpper.contains('CREDIT')) {
           type = 'income';
        } else if (descUpper.contains(' DR/') || descUpper.contains('-DR') || 
                   descUpper.contains('TO TRANSFER') || descUpper.contains('DEBIT')) {
           type = 'expense';
        }
        
        // 3. Compare with previous balance if unknown
        if (type == '' && balance != null) {
            if (i > 0 && rawEntries[i-1]['balance'] != null) {
               final prevBalance = rawEntries[i-1]['balance'];
               if (balance > prevBalance) {
                  type = 'income';
               } else if (balance <= prevBalance) {
                  type = 'expense';
               }
            }
        }
        
        // Final fallback
        if (type == '') type = 'expense';

        transactions.add(ParsedTransaction(
          date: entry['date'],
          merchant: _extractMerchant(entry['desc']),
          amount: amount,
          type: type,
          suggestedCategory: _suggestCategory(entry['desc']),
          description: entry['desc'],
        ));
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
    final normalized = dateStr.replaceAll(' ', '-').replaceAll('/', '-');
    final formats = [
      'dd-MM-yyyy', 'dd-MM-yy', 'yyyy-MM-dd',
      'dd-MMM-yyyy', 'dd-MMM-yy', 'd-MMM-yyyy', 'd-MMM-yy'
    ];
    for (final fmt in formats) {
      try {
        return DateFormat(fmt).parseStrict(normalized);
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
    if (description.isEmpty) return 'Unknown';
    String cleaned = description;
    
    // Remove common banking prefixes
    cleaned = cleaned.replaceAll(RegExp(r'^(UPI|NEFT|RTGS|IMPS|TO TRANSFER|BY TRANSFER|POS|ECOM)[/\-\s]+', caseSensitive: false), '');
    
    final parts = cleaned.split(RegExp(r'[/\-|]'));
    cleaned = parts.first.trim();
    
    if (cleaned.isEmpty) cleaned = description;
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
