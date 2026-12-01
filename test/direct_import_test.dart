import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_charts/core/data_engine.dart';
import 'package:smart_charts/state/chart_state.dart';

DataSet importText(String text) => importDataSet(
  ImportRequest(Uint8List.fromList(utf8.encode(text)), 'test.csv'),
);

void main() {
  test('Forest import immediately has a valid group and all measurements', () {
    final data = importDataSet(
      ImportRequest(
        File('sample_data/states_forest_tree_cover.csv').readAsBytesSync(),
        'forest.csv',
      ),
    );
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(chartProvider.notifier).load(data);
    final state = container.read(chartProvider)!;
    expect(state.filters, {1: 'Area'});
    expect(state.selected.length, 35);
    expect(state.ys, {2, 3, 4});
    for (final y in state.ys) {
      final plot = makePlot(
        data,
        state.x,
        y,
        state.filters,
        state.selected,
        'source',
      );
      expect(plot.problem, isNull);
      expect(plot.points.length, 35);
    }
  });

  test('Headerless import keeps the first data row automatically', () {
    final data = importText('Apple,10\nPear,20');
    expect(data.rows.first, ['Apple', '10']);
    expect(data.columns.first.name, 'Column 1');
  });

  test(
    'Automatic groups use file values rather than domain-specific names',
    () {
      final data = importText(
        'Product,Period,Sales\nPen,Q2,20\nPen,Q1,10\nBook,Q2,40\nBook,Q1,30',
      );
      expect(initialFilters(data, recommendX(data)), {1: 'Q2'});
    },
  );

  test('Unique categories need no automatic filter', () {
    final data = importText('Product,Sales\nPen,20\nBook,40');
    expect(initialFilters(data, recommendX(data)), isEmpty);
  });

  test('Unresolvable duplicates are not silently combined', () {
    final data = importText('Product,Sales\nPen,20\nPen,40');
    final plot = makePlot(data, 0, 1, initialFilters(data, 0), {
      'Pen',
    }, 'source');
    expect(plot.problem, isNotNull);
  });

  test('Empty, ragged and text-only imports report an error', () {
    expect(() => importText(''), throwsFormatException);
    expect(() => importText('Name,Value\nA,1,extra'), throwsFormatException);
    expect(
      () => importText('Name,Place\nA,North\nB,South'),
      throwsFormatException,
    );
  });
}
