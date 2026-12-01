import 'dart:convert';
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_charts/core/data_engine.dart';
import 'package:smart_charts/main.dart';
import 'package:smart_charts/state/chart_state.dart';
import 'package:smart_charts/ui/chart_controls.dart';

void main() {
  testWidgets(
    'Chart appears immediately and search controls filter it inline',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final data = importDataSet(
        ImportRequest(
          Uint8List.fromList(
            utf8.encode('State,First,Second\nAlpha,10,20\nBeta,30,40'),
          ),
          'sample.csv',
        ),
      );
      container.read(chartProvider.notifier).load(data);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SmartChartsApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LineChart), findsOneWidget);
      expect(find.text('Data & filters'), findsNothing);
      expect(find.text('View data'), findsNothing);
      expect(find.text('Sort categories'), findsNothing);
      expect(find.text('Check the table'), findsNothing);
      expect(
        tester.getTopLeft(find.byType(ChartControls)).dy,
        greaterThan(tester.getBottomLeft(find.byType(LineChart)).dy),
      );

      await tester.enterText(find.byType(TextField), 'Beta');
      await tester.pumpAndSettle();
      expect(container.read(chartProvider)!.selected, {'Alpha', 'Beta'});
      await tester.tap(find.text('Show only results'));
      await tester.pumpAndSettle();
      expect(container.read(chartProvider)!.selected, {'Beta'});
      final chart = tester.widget<LineChart>(find.byType(LineChart));
      expect(chart.data.lineBarsData.first.spots.single.y, 30);
      expect(chart.data.lineBarsData.length, 2);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      expect(container.read(chartProvider)!.selected, {'Alpha', 'Beta'});
      expect(tester.takeException(), isNull);
    },
  );
}
