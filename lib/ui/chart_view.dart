import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/data_engine.dart';
import '../state/chart_state.dart';

class ChartView extends StatefulWidget {
  const ChartView({super.key, required this.state, this.onInteractionChanged});

  final ChartState state;
  final ValueChanged<bool>? onInteractionChanged;

  @override
  State<ChartView> createState() => _ChartViewState();
}

class _AxisScale {
  const _AxisScale(this.min, this.max, this.interval);

  final double min;
  final double max;
  final double interval;
}

class _ChartViewState extends State<ChartView> {
  static const List<Color> palette = [
    Color(0xff1565c0),
    Color(0xff298ed0),
    Color(0xffa065ba),
    Color(0xffbd6527),
    Color(0xff5c6bc0),
    Color(0xffbd456b),
  ];

  final TransformationController _transformationController =
      TransformationController();

  late PlotResult plot;
  final Map<int, PlotResult> series = {};
  final Map<int, double?> medians = {};
  final Map<int, Color> colors = {};

  final List<int> _barIndexToY = [];
  List<LineBarSpot> _selectedSpots = [];

  late _AxisScale axis;
  bool _needsInitialScale = true;

  @override
  void initState() {
    super.initState();
    _transformationController.addListener(_onTransformChanged);
    prepare();
  }

  @override
  void didUpdateWidget(covariant ChartView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.state != widget.state) {
      final old = oldWidget.state;
      final current = widget.state;
      final chartChanged =
          old.data != current.data ||
          old.x != current.x ||
          old.ys != current.ys ||
          old.kind != current.kind ||
          old.sort != current.sort ||
          old.selected != current.selected ||
          old.filters != current.filters;

      prepare();

      if (chartChanged) {
        _selectedSpots = [];
        _transformationController.value = Matrix4.identity();
        _needsInitialScale = true;
      }
    }
  }

  @override
  void dispose() {
    _transformationController.removeListener(_onTransformChanged);
    _transformationController.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void prepare() {
    final s = widget.state;

    series.clear();
    medians.clear();
    colors.clear();

    final rows = s.data.rows
        .where(
          (r) =>
              s.selected.contains(r[s.x]) &&
              s.filters.entries.every((f) => r[f.key] == f.value) &&
              r[s.x].isNotEmpty,
        )
        .toList();

    final labels = rows.map((r) => r[s.x]).toSet().toList();

    if (s.sort == 'label') {
      labels.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    }

    if (s.sort == 'value' && s.ys.isNotEmpty) {
      final first = s.ys.first;
      final values = {for (final r in rows) r[s.x]: readNumber(r[first])};
      labels.sort(
        (a, b) => (values[b] ?? double.negativeInfinity).compareTo(
          values[a] ?? double.negativeInfinity,
        ),
      );
    }

    String? problem;
    var omitted = 0;
    final allValues = <double>[];

    for (final y in s.ys) {
      final result = makePlot(s.data, s.x, y, s.filters, s.selected, 'source');

      problem ??= result.problem;
      omitted += result.omitted;

      final values = {
        for (final point in result.points) point.category: point.value,
      };

      series[y] = PlotResult(
        labels
            .map((label) => PlotPoint(label, values[label] ?? double.nan))
            .toList(),
        result.omitted,
        result.problem,
      );

      medians[y] = medianOf(result.points.map((p) => p.value));
      colors[y] = palette[colors.length % palette.length];
      allValues.addAll(result.points.map((p) => p.value));
    }

    plot = PlotResult(
      labels.map((label) => PlotPoint(label, 0)).toList(),
      omitted,
      problem,
    );

    axis = _niceAxis(allValues);
  }

  _AxisScale _niceAxis(List<double> values) {
    if (values.isEmpty) {
      return const _AxisScale(0, 1, 0.2);
    }

    var rawMin = values.reduce(math.min);
    var rawMax = values.reduce(math.max);

    if (!rawMin.isFinite || !rawMax.isFinite) {
      return const _AxisScale(0, 1, 0.2);
    }

    // Keep zero visible when all values are on one side of zero. This makes
    // ordinary area/count charts easier to read while still supporting
    // negative datasets correctly.
    if (rawMin > 0) rawMin = 0;
    if (rawMax < 0) rawMax = 0;

    if (rawMin == rawMax) {
      if (rawMin == 0) {
        return const _AxisScale(0, 1, 0.2);
      }
      final padding = rawMin.abs() * 0.2;
      rawMin -= padding;
      rawMax += padding;
    }

    final range = rawMax - rawMin;
    final roughStep = range / 5;
    final step = _niceStep(roughStep);

    var minimum = (rawMin / step).floorToDouble() * step;
    var maximum = (rawMax / step).ceilToDouble() * step;

    if (minimum == maximum) {
      maximum = minimum + step;
    }

    // Avoid tiny floating-point leftovers such as -0.0000000001.
    if (minimum.abs() < step * 1e-9) minimum = 0;
    if (maximum.abs() < step * 1e-9) maximum = 0;

    return _AxisScale(minimum, maximum, step);
  }

  double _niceStep(double roughStep) {
    if (!roughStep.isFinite || roughStep <= 0) return 1;

    final power = math.pow(10, (math.log(roughStep) / math.ln10).floor());
    final fraction = roughStep / power;

    double niceFraction;
    if (fraction <= 1) {
      niceFraction = 1;
    } else if (fraction <= 2) {
      niceFraction = 2;
    } else if (fraction <= 2.5) {
      niceFraction = 2.5;
    } else if (fraction <= 5) {
      niceFraction = 5;
    } else {
      niceFraction = 10;
    }

    return niceFraction * power;
  }

  List<LineChartBarData> _buildLineBars() {
    final bars = <LineChartBarData>[];
    _barIndexToY.clear();

    for (final entry in series.entries) {
      final y = entry.key;
      final color = colors[y]!;
      final spots = <FlSpot>[];

      for (var i = 0; i < entry.value.points.length; i++) {
        final value = entry.value.points[i].value;
        spots.add(
          value.isFinite ? FlSpot(i.toDouble(), value) : FlSpot.nullSpot,
        );
      }

      bars.add(
        LineChartBarData(
          spots: spots,
          isCurved: false,
          color: color,
          barWidth: 3,
          dotData: FlDotData(
            show: true,
            getDotPainter: (spot, percent, barData, spotIndex) {
              return FlDotCirclePainter(
                radius: 4,
                color: color,
                strokeWidth: 1,
                strokeColor: Colors.white,
              );
            },
          ),
        ),
      );
      _barIndexToY.add(y);
    }

    return bars;
  }

  ExtraLinesData _buildMedianLines() {
    if (!widget.state.showMedian) {
      return const ExtraLinesData();
    }

    final lines = <HorizontalLine>[];

    for (final y in series.keys) {
      final median = medians[y];
      if (median == null) continue;

      lines.add(
        HorizontalLine(
          y: median,
          color: colors[y]!.withValues(alpha: 0.65),
          strokeWidth: 2,
          dashArray: const [8, 6],
        ),
      );
    }

    return ExtraLinesData(extraLinesOnTop: true, horizontalLines: lines);
  }

  void _handleTouch(FlTouchEvent event, LineTouchResponse? response) {
    final spots = response?.lineBarSpots;

    if (event is FlTapUpEvent) {
      setState(() {
        _selectedSpots = spots == null ? [] : List<LineBarSpot>.from(spots);
      });
    }

    if (event is FlPointerHoverEvent && spots != null && spots.isNotEmpty) {
      setState(() {
        _selectedSpots = List<LineBarSpot>.from(spots);
      });
    }
  }

  List<LineTooltipItem?> _tooltipItems(List<LineBarSpot> spots) {
    if (spots.isEmpty) return const [];

    final firstIndex = spots.first.x.round();
    final category = firstIndex >= 0 && firstIndex < plot.points.length
        ? plot.points[firstIndex].category
        : '';

    return List.generate(spots.length, (index) {
      final spot = spots[index];
      if (spot.barIndex < 0 || spot.barIndex >= _barIndexToY.length) {
        return null;
      }

      final y = _barIndexToY[spot.barIndex];
      final column = widget.state.data.columns[y].name;
      final value = formatNumber(spot.y);

      final buffer = StringBuffer();
      if (index == 0 && category.isNotEmpty) {
        buffer.writeln(category);
      }
      buffer.write('$column: $value');

      if (index == 0 && widget.state.filters.isNotEmpty) {
        buffer.write('\n');
        buffer.write(
          widget.state.filters.entries
              .map(
                (f) => '${widget.state.data.columns[f.key].name}: ${f.value}',
              )
              .join(' • '),
        );
      }

      return LineTooltipItem(
        buffer.toString(),
        TextStyle(
          color: Color.lerp(colors[y], Colors.white, 0.55),
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      );
    });
  }

  Widget _bottomTitle(double value, TitleMeta meta, bool landscape) {
    final index = value.round();

    if ((value - index).abs() > 0.001 ||
        index < 0 ||
        index >= plot.points.length) {
      return const SizedBox();
    }

    final labelWidth = landscape ? 95.0 : 110.0;

    Widget label = Transform.rotate(
      angle: math.pi / 4,
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: labelWidth,
        child: Text(
          plot.points[index].category,
          maxLines: 2,
          overflow: TextOverflow.visible,
          textAlign: TextAlign.left,
          style: TextStyle(
            fontSize: landscape ? 9 : 10,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );

    // A rotated wide label otherwise appears visually one category too far left.
    label = Transform.translate(
      offset: Offset(labelWidth / 2, 0),
      child: label,
    );

    return SideTitleWidget(meta: meta, space: 6, child: label);
  }

  double _leftTitleWidth(BuildContext context) {
    // Reserve only the width the Y-axis numbers actually need.
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    final style = DefaultTextStyle.of(
      context,
    ).style.merge(const TextStyle(fontSize: 11, fontWeight: FontWeight.w500));
    var width = 0.0;
    for (
      var value = axis.min;
      value <= axis.max + axis.interval * 0.001;
      value += axis.interval
    ) {
      painter.text = TextSpan(text: formatNumber(value), style: style);
      painter.layout();
      width = math.max(width, painter.width);
    }
    painter.dispose();
    return width.ceilToDouble() + 8; // Label spacing (6) plus rounding room.
  }

  Widget _leftTitle(double value, TitleMeta meta) {
    if (value < axis.min - axis.interval * 0.001 ||
        value > axis.max + axis.interval * 0.001) {
      return const SizedBox();
    }

    return SideTitleWidget(
      meta: meta,
      space: 6,
      child: Text(
        formatNumber(value),
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
      ),
    );
  }

  void _applyInitialScale(double width) {
    if (!_needsInitialScale || width <= 0 || plot.points.isEmpty) return;

    _needsInitialScale = false;

    // Keep readable category spacing so the chart can pan horizontally.
    // This initial layout scale is fixed; user zoom gestures are disabled.
    const spacingPerCategory = 60.0;
    final gaps = math.max(1, plot.points.length - 1);
    final requiredWidth = gaps * spacingPerCategory;
    final chartWidth = math.max(width, requiredWidth);
    final scale = chartWidth / width;

    if (scale <= 1.01) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _transformationController.value = Matrix4.identity()
        ..scaleByDouble(scale, 1, 1, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (plot.problem != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: const Text(
                  'Repeated categories remain after automatic grouping. Choose another X-axis column or import one row per category.',
                ),
              )
            else if (plot.points.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'No values to plot. Check your selections and filters.',
                ),
              )
            else ...[
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  for (final y in series.keys)
                    Text(
                      '● ${s.data.columns[y].name}${s.showMedian && medians[y] != null ? " • median ${formatNumber(medians[y]!)}" : ""}',
                      style: TextStyle(
                        color: colors[y],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final height = landscape ? 290.0 : 430.0;
                  final plotWidth =
                      constraints.maxWidth - _leftTitleWidth(context) - 2;
                  _applyInitialScale(plotWidth);

                  final bars = _buildLineBars();

                  return Listener(
                    key: const ValueKey('multiline-viewport'),
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (_) =>
                        widget.onInteractionChanged?.call(true),
                    onPointerUp: (_) =>
                        widget.onInteractionChanged?.call(false),
                    onPointerCancel: (_) =>
                        widget.onInteractionChanged?.call(false),
                    child: SizedBox(
                      height: height,
                      child: LineChart(
                        LineChartData(
                          minX: 0,
                          maxX: plot.points.length <= 1
                              ? 1
                              : (plot.points.length - 1).toDouble(),
                          minY: axis.min,
                          maxY: axis.max,
                          lineBarsData: bars,
                          extraLinesData: _buildMedianLines(),
                          showingTooltipIndicators: _selectedSpots.isEmpty
                              ? const []
                              : [ShowingTooltipIndicators(_selectedSpots)],
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            bottomTitles: AxisTitles(
                              axisNameWidget: Text(
                                s.data.columns[s.x].name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              axisNameSize: 28,
                              sideTitles: SideTitles(
                                showTitles: true,
                                interval: 1,
                                reservedSize: landscape ? 72 : 96,
                                getTitlesWidget: (value, meta) =>
                                    _bottomTitle(value, meta, landscape),
                              ),
                            ),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                interval: axis.interval,
                                reservedSize: _leftTitleWidth(context),
                                getTitlesWidget: _leftTitle,
                              ),
                            ),
                          ),
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: true,
                            horizontalInterval: axis.interval,
                            verticalInterval: 1,
                            getDrawingHorizontalLine: (value) => FlLine(
                              color: const Color(0xffdfe5ef),
                              strokeWidth: 1,
                            ),
                            getDrawingVerticalLine: (value) => FlLine(
                              color: const Color(0xffedf2fa),
                              strokeWidth: 0.8,
                            ),
                          ),
                          borderData: FlBorderData(
                            show: true,
                            border: const Border(
                              left: BorderSide(color: Colors.black87, width: 2),
                              bottom: BorderSide(
                                color: Colors.black87,
                                width: 2,
                              ),
                            ),
                          ),
                          lineTouchData: LineTouchData(
                            enabled: true,
                            handleBuiltInTouches: false,
                            touchSpotThreshold: 28,
                            distanceCalculator: (touch, spot) {
                              final dx = touch.dx - spot.dx;
                              final dy = touch.dy - spot.dy;
                              return math.sqrt(dx * dx + dy * dy);
                            },
                            touchCallback: _handleTouch,
                            touchTooltipData: LineTouchTooltipData(
                              getTooltipColor: (_) => const Color(
                                0xff102a50,
                              ).withValues(alpha: 0.95),
                              fitInsideHorizontally: true,
                              fitInsideVertically: true,
                              maxContentWidth: 260,
                              tooltipMargin: 10,
                              getTooltipItems: _tooltipItems,
                            ),
                          ),
                        ),
                        duration: const Duration(milliseconds: 180),
                        transformationConfig: FlTransformationConfig(
                          scaleAxis: FlScaleAxis.free,
                          minScale: 1,
                          maxScale: double.infinity,
                          panEnabled: true,
                          scaleEnabled: false,
                          transformationController: _transformationController,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
            if (plot.omitted > 0)
              Text(
                '${plot.omitted} missing/invalid measurement(s) or blank labels excluded; gaps are not treated as zero.',
              ),
          ],
        ),
      ),
    );
  }
}
