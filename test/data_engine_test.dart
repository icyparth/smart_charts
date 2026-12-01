import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_charts/core/data_engine.dart';

RawTable parse(String text, [String name = 'test.csv']) =>
    parseImport(ImportRequest(Uint8List.fromList(utf8.encode(text)), name));

void main() {
  test(
    'Forest fixture: mixed measurement rows blocked; selection changes median',
    () {
      final raw = parseImport(
        ImportRequest(
          File('sample_data/states_forest_tree_cover.csv').readAsBytesSync(),
          'forest.csv',
        ),
      );
      expect(raw.suggestedHeader, 0);
      final data = buildDataSet(raw, raw.suggestedHeader);
      expect(data.rows.length, 70);
      expect(data.values(0).length, 35);
      expect(recommendX(data), 0);
      expect(
        makePlot(data, 0, 2, {}, data.values(0).toSet(), 'source').problem,
        isNotNull,
      );
      final all = makePlot(
        data,
        0,
        2,
        {1: 'Area'},
        data.values(0).toSet(),
        'source',
      );
      expect(all.problem, isNull);
      expect(all.points.length, 35);
      final chosen = makePlot(
        data,
        0,
        2,
        {1: 'Area'},
        {'Andhra Pradesh', 'Arunachal Pradesh'},
        'source',
      );
      expect(medianOf(chosen.points.map((p) => p.value)), 3891.5);
      final percent = makePlot(
        data,
        0,
        2,
        {1: 'Percentage of Geographical area'},
        {'Andhra Pradesh', 'Arunachal Pradesh'},
        'source',
      );
      expect(
        medianOf(percent.points.map((p) => p.value)),
        closeTo(1.66, .00001),
      );
    },
  );
  test('Different names and column order do not depend on forest schema', () {
    final data = buildDataSet(
      parse('Revenue,Product,Units\n120,Notebook,4\n80,Pen,10\n300,Backpack,3'),
      0,
    );
    expect(recommendX(data), 1);
    final plot = makePlot(data, 1, 0, {}, {'Notebook', 'Pen'}, 'source');
    expect(medianOf(plot.points.map((p) => p.value)), 100);
  });
  test('Headerless import retains first row', () {
    final raw = parse('Apple,10\nPear,20');
    expect(raw.suggestedHeader, -1);
    final data = buildDataSet(raw, -1);
    expect(data.rows.first, ['Apple', '10']);
    expect(data.rows.length, 2);
  });
  test('Title row can be excluded by choosing the real header', () {
    final raw = parse('Sales report\nProduct,Value\nA,10\nB,20');
    expect(raw.suggestedHeader, 1);
    expect(buildDataSet(raw, 1).rows.length, 2);
  });
  test('Quoted labels, BOM, CRLF and TSV', () {
    final raw = parse('\uFEFFPlace,Value\r\n"North, East",12\r\nSouth,5\r\n');
    expect(raw.rows[1][0], 'North, East');
    expect(parse('Place\tValue\nNorth\t12', 'file.tsv').rows[1], [
      'North',
      '12',
    ]);
  });
  test('Ragged table rejected rather than silently discarding cells', () {
    expect(
      () => buildDataSet(parse('A,B\nx,1,extra'), 0),
      throwsFormatException,
    );
  });
  test('Missing numbers omitted, not replaced with zero', () {
    final data = buildDataSet(parse('Name,Value\nA,10\nB,\nC,30'), 0);
    final plot = makePlot(data, 0, 1, {}, {'A', 'B', 'C'}, 'source');
    expect(plot.omitted, 1);
    expect(medianOf(plot.points.map((p) => p.value)), 20);
    expect(makePlot(data, 0, 1, {}, {}, 'source').points, isEmpty);
  });
  test('Invalid and ambiguous numbers are not guessed', () {
    for (final value in ['12abc', '1,234', '12%', 'NaN', 'Infinity', '1e999']) {
      expect(readNumber(value), isNull);
    }
    expect(readNumber('-12.5'), -12.5);
    expect(readNumber('1e3'), 1000);
  });
  test('Median handles empty, singleton, even, odd and zero', () {
    expect(medianOf([]), isNull);
    expect(medianOf([0]), 0);
    expect(medianOf([20, 10]), 15);
    expect(medianOf([30, 10, 20]), 20);
    expect(formatNumber(100), '100');
    expect(formatNumber(0), '0');
  });
  test('Duplicate header names get distinct display names', () {
    final data = buildDataSet(parse('Name,Value,Value\nA,1,2'), 0);
    expect(data.columns.map((c) => c.name), ['Name', 'Value', 'Value (2)']);
  });
  test('All categories remain available beyond 200', () {
    final raw = RawTable('large', [
      ['Label', 'Value'],
      for (var i = 0; i < 201; i++) ['$i', '$i'],
    ], 0);
    final data = buildDataSet(raw, 0);
    expect(
      makePlot(data, 0, 1, {}, data.values(0).toSet(), 'source').points.length,
      201,
    );
  });
}
