import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data_engine.dart';

class ChartState {
  ChartState({
    required this.data,
    required this.x,
    required this.ys,
    required this.selected,
    this.filters = const {},
    this.kind = 'line',
    this.sort = 'source',
    this.showMedian = true,
  });
  final DataSet data;
  final int x;
  final Set<int> ys;
  final Set<String> selected;
  final Map<int, String> filters;
  final String kind;
  final String sort;
  final bool showMedian;
  ChartState copy({
    int? x,
    Set<int>? ys,
    Set<String>? selected,
    Map<int, String>? filters,
    String? kind,
    String? sort,
    bool? showMedian,
  }) => ChartState(
    data: data,
    x: x ?? this.x,
    ys: ys ?? this.ys,
    selected: selected ?? this.selected,
    filters: filters ?? this.filters,
    kind: kind ?? this.kind,
    sort: sort ?? this.sort,
    showMedian: showMedian ?? this.showMedian,
  );
}

final chartProvider = NotifierProvider<ChartController, ChartState?>(
  ChartController.new,
);

class ChartController extends Notifier<ChartState?> {
  @override
  ChartState? build() => null;
  void load(DataSet data) {
    final x = recommendX(data);
    final ys = data.columns
        .where((c) => c.numeric && c.index != x)
        .map((c) => c.index)
        .toSet();
    state = ChartState(
      data: data,
      x: x,
      ys: ys,
      selected: data.values(x).toSet(),
      filters: initialFilters(data, x),
    );
  }

  void update(ChartState value) {
    // Dropdown filters are for categorical/text grouping columns only.
    // Numeric columns are measurements; if a stale numeric filter exists
    // (for example after a hot reload from an older build), discard it.
    final validFilters = <int, String>{};
    for (final entry in value.filters.entries) {
      final column = value.data.columns[entry.key];
      if (column.index != value.x &&
          !column.numeric &&
          !value.ys.contains(column.index) &&
          column.distinctCount > 1) {
        validFilters[entry.key] = entry.value;
      }
    }
    state = value.copy(filters: validFilters);
  }

  void selectX(int x) {
    final s = state!;
    final ys = s.ys.where((y) => y != x).toSet();
    if (ys.isEmpty) {
      ys.addAll(
        s.data.columns
            .where((c) => c.numeric && c.index != x)
            .map((c) => c.index),
      );
    }
    state = s.copy(
      x: x,
      filters: initialFilters(s.data, x),
      selected: s.data.values(x).toSet(),
      ys: ys,
    );
  }

  void reset() => load(state!.data);
  void clear() => state = null;
}
