import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/chart_state.dart';

class FiltersSheet extends ConsumerStatefulWidget {
  const FiltersSheet({super.key});
  @override
  ConsumerState<FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends ConsumerState<FiltersSheet> {
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(chartProvider)!;
    final controller = ref.read(chartProvider.notifier);
    final valueLists = {
      for (final c in s.data.columns) c.index: s.data.values(c.index),
    };
    final all = [...valueLists[s.x]!];
    final xName = s.data.columns[s.x].name;
    final matches =
        all
            .where(
              (v) => v.toLowerCase().contains(search.text.trim().toLowerCase()),
            )
            .toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return Column(
      children: [
        ListTile(
          title: const Text('Data & filters'),
          trailing: IconButton(
            tooltip: 'Close filters',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              16 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            children: [
              DropdownButtonFormField<int>(
                key: ValueKey('x-${s.x}'),
                initialValue: s.x,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'X-axis'),
                items: s.data.columns
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.index,
                        child: Text(c.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  search.clear();
                  controller.selectX(v!);
                },
              ),
              const SizedBox(height: 12),
              const Text('Y-axis • coloured lines on one chart'),
              Wrap(
                spacing: 8,
                children: s.data.columns
                    .where((c) => c.numeric && c.index != s.x)
                    .map(
                      (c) => FilterChip(
                        label: Text(c.name),
                        selected: s.ys.contains(c.index),
                        onSelected: (checked) {
                          final ys = {...s.ys};
                          checked ? ys.add(c.index) : ys.remove(c.index);
                          final filters = {...s.filters}..remove(c.index);
                          controller.update(s.copy(ys: ys, filters: filters));
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              const Text(
                'Line chart • category spacing follows the selected order.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: s.sort,
                key: ValueKey('sort-${s.sort}'),
                decoration: const InputDecoration(labelText: 'Sort categories'),
                items: const [
                  DropdownMenuItem(
                    value: 'source',
                    child: Text('Source order'),
                  ),
                  DropdownMenuItem(value: 'label', child: Text('Label A–Z')),
                  DropdownMenuItem(
                    value: 'value',
                    child: Text(
                      'Value high to low (first selected measurement)',
                    ),
                  ),
                ],
                onChanged: (v) => controller.update(s.copy(sort: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Median line'),
                subtitle: const Text(
                  'Calculated from the values currently plotted',
                ),
                value: s.showMedian,
                onChanged: (v) => controller.update(s.copy(showMedian: v)),
              ),
              const Divider(),
              const Text(
                'Column filters',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const Text(
                'Choose a group when text categories repeat. Numeric measurement columns are not shown as dropdown filters.',
              ),
              for (final c in s.data.columns.where(
                (c) =>
                    c.index != s.x &&
                    !c.numeric &&
                    !s.ys.contains(c.index) &&
                    valueLists[c.index]!.length > 1 &&
                    valueLists[c.index]!.length <= 200,
              ))
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('filter-${c.index}-${s.filters[c.index]}'),
                    initialValue: s.filters.containsKey(c.index)
                        ? 'v${valueLists[c.index]!.indexOf(s.filters[c.index]!)}'
                        : 'all',
                    isExpanded: true,
                    decoration: InputDecoration(labelText: c.name),
                    items: [
                      const DropdownMenuItem(
                        value: 'all',
                        child: Text('All values'),
                      ),
                      for (var i = 0; i < valueLists[c.index]!.length; i++)
                        DropdownMenuItem(
                          value: 'v$i',
                          child: Text(
                            valueLists[c.index]![i].isEmpty
                                ? '(blank)'
                                : valueLists[c.index]![i],
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      final filters = {...s.filters};
                      if (v == 'all') {
                        filters.remove(c.index);
                      } else {
                        filters[c.index] =
                            valueLists[c.index]![int.parse(v!.substring(1))];
                      }
                      controller.update(s.copy(filters: filters));
                    },
                  ),
                ),
              const SizedBox(height: 20),
              Text(
                '$xName: ${s.selected.length} / ${all.length} selected',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Search $xName',
                  hintText:
                      xName.toLowerCase().contains('state') ||
                          xName.toLowerCase().contains('ut')
                      ? 'Type a state or UT name'
                      : 'Type a category name',
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () =>
                        controller.update(s.copy(selected: all.toSet())),
                    child: const Text('Select all'),
                  ),
                  TextButton(
                    onPressed: () => controller.update(s.copy(selected: {})),
                    child: const Text('Clear all'),
                  ),
                  TextButton(
                    onPressed: () => controller.update(
                      s.copy(selected: {...s.selected, ...matches}),
                    ),
                    child: const Text('Select results'),
                  ),
                ],
              ),
              const Text(
                'Search only changes this list. Existing selections are kept.',
              ),
              if (matches.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No matching categories.'),
                ),
              if (matches.length > 300)
                const Text(
                  'Showing the first 300 matches. Search to narrow the list. Select results applies to every match.',
                ),
              ...matches
                  .take(300)
                  .map(
                    (v) => CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(v.isEmpty ? '(blank)' : v),
                      value: s.selected.contains(v),
                      onChanged: (checked) {
                        final selected = {...s.selected};
                        checked! ? selected.add(v) : selected.remove(v);
                        controller.update(s.copy(selected: selected));
                      },
                    ),
                  ),
              OutlinedButton(
                onPressed: () {
                  search.clear();
                  controller.reset();
                },
                child: const Text('Reset all chart settings'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
