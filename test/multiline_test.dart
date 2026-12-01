import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_charts/core/data_engine.dart';
import 'package:smart_charts/state/chart_state.dart';
import 'package:smart_charts/ui/chart_view.dart';

void main() {
  testWidgets(
    'fl_chart renders multiple series and preserves missing-value gaps',
    (tester) async {
      final data = buildDataSet(
        const RawTable('test', [
          ['Item', 'First', 'Second'],
          ['A', '10', '100'],
          ['B', '', '200'],
          ['C', '30', '300'],
        ], 0),
        0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ChartView(
                state: ChartState(
                  data: data,
                  x: 0,
                  ys: {1, 2},
                  selected: {'A', 'B', 'C'},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chart = tester.widget<LineChart>(find.byType(LineChart));
      expect(chart.data.lineBarsData.length, 2);
      expect(chart.data.lineBarsData[0].spots.length, 3);
      expect(chart.data.lineBarsData[0].spots[1], FlSpot.nullSpot);
      expect(chart.data.lineBarsData[1].spots.map((s) => s.y), [100, 200, 300]);
      expect(chart.data.extraLinesData.horizontalLines.length, 2);
      expect(tester.takeException(), isNull);
    },
  );
}
