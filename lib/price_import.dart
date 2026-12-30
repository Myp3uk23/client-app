import 'dart:convert';
import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';

/// Читает Excel (.xlsx) или CSV (.csv) и возвращает список:
/// [{'brand': 'Apple', 'model': 'iPhone 13', 'price': 9500.0}, ...]
Future<List<Map<String, dynamic>>> pickAndParsePriceFile() async {
  final result = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['xlsx', 'csv'],
    withData: true,
    allowMultiple: false,
  );
  if (result == null || result.files.isEmpty) return [];

  final file = result.files.single;
  final bytes = file.bytes ??
      (file.path != null ? await File(file.path!).readAsBytes() : null);
  if (bytes == null) return [];

  final ext = (file.extension ?? '').toLowerCase();
  if (ext == 'xlsx') {
    return _parseXlsx(bytes);
  } else {
    return _parseCsv(bytes);
  }
}

double? _parsePrice(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  final s = v
      .toString()
      .replaceAll(',', '.')
      .replaceAll(RegExp(r'[^0-9.]'), '');
  return double.tryParse(s);
}

List<Map<String, dynamic>> _parseXlsx(List<int> bytes) {
  final excel = Excel.decodeBytes(bytes);
  if (excel.tables.isEmpty) return [];
  final sheet = excel.tables[excel.tables.keys.first]!;
  final rows = sheet.rows;
  if (rows.isEmpty) return [];

  int brandCol = 0;
  int modelCol = 1;
  int priceCol = 2;
  int startRow = 0;

  final firstRow = rows.first
      .map((c) => (c?.value?.toString() ?? '').toLowerCase())
      .toList();
  final joined = firstRow.join(' ');
  if (joined.contains('цен') ||
      joined.contains('price') ||
      joined.contains('модел') ||
      joined.contains('model')) {
    startRow = 1;
    for (var i = 0; i < firstRow.length; i++) {
      final t = firstRow[i];
      if (t.contains('марк') || t.contains('brand') || t.contains('производ')) {
        brandCol = i;
      }
      if (t.contains('модел') || t.contains('model')) modelCol = i;
      if (t.contains('цен') || t.contains('price') || t.contains('стоим')) {
        priceCol = i;
      }
    }
  }

  final out = <Map<String, dynamic>>[];
  for (var r = startRow; r < rows.length; r++) {
    final row = rows[r];
    if (row.length <= priceCol) continue;
    final brand = row.length > brandCol
        ? (row[brandCol]?.value?.toString() ?? '').trim()
        : '';
    final model = row.length > modelCol
        ? (row[modelCol]?.value?.toString() ?? '').trim()
        : '';
    final price = _parsePrice(row[priceCol]?.value);
    if (model.isNotEmpty && price != null && price > 0) {
      out.add({
        'brand': brand.isEmpty ? 'Другие' : brand,
        'model': model,
        'price': price,
      });
    }
  }
  return out;
}

List<Map<String, dynamic>> _parseCsv(List<int> bytes) {
  var text = utf8.decode(bytes, allowMalformed: true);
  if (text.startsWith('\uFEFF')) text = text.substring(1);

  final lines = text
      .split(RegExp(r'\r?\n'))
      .where((l) => l.trim().isNotEmpty)
      .toList();
  if (lines.isEmpty) return [];

  final delimiter = lines.first.contains(';') ? ';' : ',';
  final out = <Map<String, dynamic>>[];

  var start = 0;
  final headerLower = lines.first.toLowerCase();
  if (headerLower.contains('цен') ||
      headerLower.contains('price') ||
      headerLower.contains('модел')) {
    start = 1;
  }

  for (var i = start; i < lines.length; i++) {
    final cells = lines[i]
        .split(delimiter)
        .map((e) => e.trim().replaceAll('"', ''))
        .toList();
    if (cells.length < 2) continue;

    String brand;
    String model;
    double? price;

    if (cells.length >= 3) {
      brand = cells[0];
      model = cells[1];
      price = _parsePrice(cells[2]);
    } else {
      brand = 'Другие';
      model = cells[0];
      price = _parsePrice(cells[1]);
    }

    if (model.isNotEmpty && price != null && price > 0) {
      out.add({
        'brand': brand.isEmpty ? 'Другие' : brand,
        'model': model,
        'price': price,
      });
    }
  }
  return out;
}на
