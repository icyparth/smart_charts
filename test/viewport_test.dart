import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_charts/core/data_engine.dart';
import 'package:smart_charts/state/chart_state.dart';
import 'package:smart_charts/ui/chart_view.dart';

void main() {
  testWidgets('ChartView uses fl_chart with readable Y-axis ticks', (
    tester,
  ) async {
    final data = buildDataSet(
      const RawTable('sample', [
        ['Item', 'Amount'],
        ['A', '10000'],
        ['B', '30000'],
        ['C', '77700'],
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
                ys: {1},
                selected: {'A', 'B', 'C'},
                kind: 'line',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final chart = tester.widget<LineChart>(find.byType(LineChart));
    expect(chart.data.minY, 0);
    expect(chart.data.maxY, 80000);
    expect(chart.data.titlesData.leftTitles.sideTitles.interval, 20000);
    expect(find.byKey(const ValueKey('multiline-viewport')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Zoom controls and reset remain available', (tester) async {
    final data = buildDataSet(
      const RawTable('sample', [
        ['Item', 'Amount'],
        ['A', '10'],
        ['B', '30'],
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
                ys: {1},
                selected: {'A', 'B'},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1.0×'), findsOneWidget);
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pump();
    expect(find.text('1.3×'), findsOneWidget);

    await tester.tap(find.text('Reset view'));
    await tester.pump();
    expect(find.text('1.0×'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
