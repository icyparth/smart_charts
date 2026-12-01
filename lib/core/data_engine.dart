import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';

// Pure Dart: no UI, domain-specific names, or network dependencies.
class ImportRequest {
  const ImportRequest(this.bytes, this.name);
  final Uint8List bytes;
  final String name;
}

class RawTable {
  const RawTable(this.name, this.rows, this.suggestedHeader);
  final String name;
  final List<List<String>> rows;
  final int suggestedHeader; // -1 means no header.
}

RawTable parseImport(ImportRequest request) {
  if (request.bytes.length > 5 * 1024 * 1024) {
    throw const FormatException('This version supports files up to 5 MB.');
  }
  String text;
  try {
    text = utf8.decode(request.bytes).replaceFirst(RegExp(r'^\uFEFF'), '');
  } on FormatException {
    throw const FormatException('Save the file as CSV UTF-8 and import again.');
  }
  if (text.contains('\u0000')) {
    throw const FormatException(
      'This does not appear to be a UTF-8 text file.',
    );
  }
  final codec = request.name.toLowerCase().endsWith('.tsv')
      ? Csv(fieldDelimiter: '\t', dynamicTyping: false)
      : Csv(dynamicTyping: false);
  final rows = codec
      .decode(text)
      .map((row) => row.map((v) => v.toString().trim()).toList())
      .where((row) => row.any((v) => v.isNotEmpty))
      .toList();
  if (rows.isEmpty) throw const FormatException('The file has no data.');
  if (rows.length > 20001 || rows.any((r) => r.length > 100)) {
    throw const FormatException(
      'This version supports 20,000 rows and 100 columns.',
    );
  }
  return RawTable(request.name, rows, suggestHeader(rows));
}

// Conservative dot-decimal parser. Never guess decimal/thousands separators,
// currencies or percent conversions. Preserve the original cell strings.
double? readNumber(String value) {
  final s = value.trim();
  if (!RegExp(r'^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?$').hasMatch(s)) {
    return null;
  }
  final n = double.tryParse(s);
  return n != null && n.isFinite ? n : null;
}

int suggestHeader(List<List<String>> rows) {
  // Detect a text header above numeric data; otherwise keep the first row.
  for (var i = 0; i < rows.length - 1 && i < 20; i++) {
    final candidate = rows[i];
    final next = rows
        .skip(i + 1)
        .take(8)
        .where((r) => r.length == candidate.length)
        .toList();
    if (candidate.length < 2 || next.isEmpty) continue;
    var transitions = 0;
    for (var c = 0; c < candidate.length; c++) {
      final numeric = next.where((r) => readNumber(r[c]) != null).length;
      if (candidate[c].isNotEmpty &&
          readNumber(candidate[c]) == null &&
          numeric / next.length >= .8) {
        transitions++;
      }
    }
    if (transitions > 0 && candidate.every((v) => readNumber(v) == null)) {
      return i;
    }
  }
  return -1;
}

class DataColumnInfo {
  const DataColumnInfo(this.index, this.name, this.numeric, this.distinctCount);
  final int index;
  final String name;
  final bool numeric;
  final int distinctCount;
}

class DataSet {
  const DataSet(this.name, this.columns, this.rows, this.warnings);
  final String name;
  final List<DataColumnInfo> columns;
  final List<List<String>> rows;
  final List<String> warnings;
  List<String> values(int column) =>
      rows.map((r) => r[column]).toSet().toList();
}

DataSet buildDataSet(RawTable raw, int header) {
  if (header < -1 || header >= raw.rows.length) {
    throw const FormatException('Invalid header row.');
  }
  final body = raw.rows.skip(header + 1).toList();
  if (body.isEmpty) {
    throw const FormatException('There are no rows below this header.');
  }
  final width = header < 0 ? body.first.length : raw.rows[header].length;
  if (body.any((r) => r.length != width)) {
    throw const FormatException(
      'Rows have different numbers of cells. Repair the CSV so each data row has the same number of cells. No rows were discarded.',
    );
  }
  final warnings = <String>[];
  if (header == -1) {
    warnings.add(
      'No header detected. Column names are generated; the first row is retained.',
    );
  }
  if (header > 0) {
    warnings.add('$header leading row(s) excluded above the detected header.');
  }
  final used = <String>{};
  final columns = List.generate(width, (c) {
    final original = header < 0 ? '' : raw.rows[header][c];
    final base = original.isEmpty ? 'Column ${c + 1}' : original;
    var name = base;
    var suffix = 2;
    while (used.contains(name)) {
      name = '$base (${suffix++})';
    }
    used.add(name);
    final nonempty = body.map((r) => r[c]).where((v) => v.isNotEmpty).toList();
    final count = nonempty.where((v) => readNumber(v) != null).length;
    // Mixed numeric/text columns remain selectable if mostly numeric; any omitted
    // values are counted prominently in the chart, never converted to zero.
    final numeric = nonempty.isNotEmpty && count / nonempty.length >= .8;
    if (count > 0 && count != nonempty.length) {
      warnings.add(
        '$name: ${nonempty.length - count} non-numeric value(s). Check number formatting.',
      );
    }
    return DataColumnInfo(c, name, numeric, nonempty.toSet().length);
  });
  return DataSet(raw.name, columns, body, warnings);
}

int recommendX(DataSet data) {
  final text = data.columns.where((c) => !c.numeric).toList()
    ..sort((a, b) {
      final byCount = b.distinctCount.compareTo(a.distinctCount);
      return byCount != 0 ? byCount : a.index.compareTo(b.index);
    });
  return text.isNotEmpty ? text.first.index : 0;
}

class PlotPoint {
  const PlotPoint(this.category, this.value);
  final String category;
  final double value;
}

class PlotResult {
  const PlotResult(this.points, this.omitted, this.problem);
  final List<PlotPoint> points;
  final int omitted;
  final String? problem;
}

PlotResult makePlot(
  DataSet data,
  int x,
  int y,
  Map<int, String> filters,
  Set<String> selected,
  String sort,
) {
  final rows = data.rows
      .where(
        (r) =>
            selected.contains(r[x]) &&
            filters.entries.every((f) => r[f.key] == f.value),
      )
      .toList();
  final seen = <String>{};
  for (final row in rows) {
    if (!seen.add(row[x])) {
      return const PlotResult(
        [],
        0,
        'More than one row exists for a selected category. Use the column filters to choose one group. This version does not combine rows automatically.',
      );
    }
  }
  final points = <PlotPoint>[];
  var omitted = 0;
  for (final row in rows) {
    final n = readNumber(row[y]);
    if (n == null || row[x].isEmpty) {
      omitted++;
      continue;
    }
    points.add(PlotPoint(row[x], n));
  }
  if (sort == 'label') points.sort((a, b) => a.category.compareTo(b.category));
  if (sort == 'value') points.sort((a, b) => b.value.compareTo(a.value));
  return PlotResult(points, omitted, null);
}

double? medianOf(Iterable<double> values) {
  final sorted = values.toList()..sort();
  if (sorted.isEmpty) return null;
  final middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle]
      : sorted[middle - 1] / 2 + sorted[middle] / 2;
}

String formatNumber(num n) {
  if (n.abs() >= 1e9 || (n != 0 && n.abs() < .001)) {
    return n.toStringAsExponential(3);
  }
  return n.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
}

// A top-level function can run in a background isolate through compute().
DataSet importDataSet(ImportRequest request) {
  final raw = parseImport(request);
  final data = buildDataSet(raw, raw.suggestedHeader);
  final x = recommendX(data);
  if (!data.columns.any((c) => c.numeric && c.index != x)) {
    throw const FormatException(
      'No numeric measurement found. Import a CSV/TSV with a category column '
      'and at least one numeric measurement column.',
    );
  }
  return data;
}

// Repeated categories often belong to different groups (for example, units).
// Start with the first group in file order; the inline dropdown shows the choice.
Map<int, String> initialFilters(DataSet data, int x) {
  var rows = data.rows.where((row) => row[x].isNotEmpty).toList();
  final filters = <int, String>{};
  for (final column in data.columns) {
    if (rows.map((row) => row[x]).toSet().length == rows.length) break;
    if (column.index == x || column.numeric || column.distinctCount <= 1) {
      continue;
    }
    final values = rows.map((row) => row[column.index]).toSet();
    if (values.length <= 1) continue;
    final firstValue = rows.first[column.index];
    filters[column.index] = firstValue;
    rows = rows.where((row) => row[column.index] == firstValue).toList();
  }
  return filters;
}
