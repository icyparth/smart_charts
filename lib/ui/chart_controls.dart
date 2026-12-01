import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/data_engine.dart';
import '../state/chart_state.dart';

// Search is local UI state. Selections are shared chart state in Riverpod.
class ChartControls extends ConsumerStatefulWidget {
  const ChartControls({super.key});

  @override
  ConsumerState<ChartControls> createState() => _ChartControlsState();
}

class _ChartControlsState extends ConsumerState<ChartControls> {
  final search = TextEditingController();
  bool categoriesOpen = false;
  DataSet? cachedData;
  Map<int, List<String>> valueLists = {};

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chartProvider)!;
    final controller = ref.read(chartProvider.notifier);
    // Scan the dataset once per import, not on every search keystroke.
    if (cachedData != state.data) {
      cachedData = state.data;
      valueLists = {
        for (final c in state.data.columns) c.index: state.data.values(c.index),
      };
    }
    final all = valueLists[state.x]!;
    final xName = state.data.columns[state.x].name;
    final query = search.text.trim().toLowerCase();
    final matches = all
        .where((value) => value.toLowerCase().contains(query))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Choose what to show',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        // Search is always visible. Typing opens matching categories;
        // the arrow opens/closes the list without requiring keyboard input.
        TextField(
          controller: search,
          onChanged: (_) => setState(() => categoriesOpen = true),
          decoration: InputDecoration(
            hintText: 'Search $xName',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (search.text.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(search.clear),
                  ),
                IconButton(
                  tooltip: categoriesOpen
                      ? 'Hide categories'
                      : 'Show categories',
                  icon: Icon(
                    categoriesOpen ? Icons.expand_less : Icons.expand_more,
                  ),
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    setState(() => categoriesOpen = !categoriesOpen);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text('${state.selected.length} of ${all.length} selected'),
        if (categoriesOpen) ...[
          // These actions affect all categories, even while searching.
          Row(
            children: [
              TextButton(
                onPressed: () =>
                    controller.update(state.copy(selected: all.toSet())),
                child: const Text('Select all'),
              ),
              TextButton(
                onPressed: () => controller.update(state.copy(selected: {})),
                child: const Text('Clear all'),
              ),
            ],
          ),
          // Searching only narrows the list; checkboxes update the chart.
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No matching categories.'),
            )
          else
            SizedBox(
              height: matches.length <= 4 ? matches.length * 56.0 : 224,
              child: ListView.builder(
                primary: false,
                itemExtent: 56,
                itemCount: matches.length,
                itemBuilder: (context, index) {
                  final value = matches[index];
                  return CheckboxListTile(
                    key: ValueKey(value),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      value.isEmpty ? '(blank)' : value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    value: state.selected.contains(value),
                    onChanged: (checked) {
                      final selected = {...state.selected};
                      if (checked == true) {
                        selected.add(value);
                      } else {
                        selected.remove(value);
                      }
                      controller.update(state.copy(selected: selected));
                    },
                  );
                },
              ),
            ),
        ],
        const Divider(height: 32),
        const Text('X-axis', style: TextStyle(fontWeight: FontWeight.bold)),
        Wrap(
          spacing: 8,
          children: state.data.columns
              .map(
                (c) => FilterChip(
                  label: Text(c.name),
                  selected: state.x == c.index,
                  onSelected: (checked) {
                    if (!checked) return;
                    search.clear();
                    setState(() => categoriesOpen = false);
                    controller.selectX(c.index);
                  },
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 16),
        const Text('Y-axis', style: TextStyle(fontWeight: FontWeight.bold)),
        Wrap(
          spacing: 8,
          children: state.data.columns
              .where((c) => c.numeric && c.index != state.x)
              .map(
                (c) => FilterChip(
                  label: Text(c.name),
                  selected: state.ys.contains(c.index),
                  onSelected: (checked) {
                    final ys = {...state.ys};
                    checked ? ys.add(c.index) : ys.remove(c.index);
                    controller.update(state.copy(ys: ys));
                  },
                ),
              )
              .toList(),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Median line'),
          subtitle: const Text('Calculated from the selected data'),
          value: state.showMedian,
          onChanged: (value) =>
              controller.update(state.copy(showMedian: value)),
        ),
        OutlinedButton(
          onPressed: () {
            search.clear();
            setState(() => categoriesOpen = false);
            controller.reset();
          },
          child: const Text('Reset selections'),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
