import 'package:flutter/material.dart';
import '../core/data_engine.dart';
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.raw});
  final RawTable raw;
  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}
class _ReviewScreenState extends State<ReviewScreen> {
  late int header = widget.raw.suggestedHeader;
  String? error;
  @override
  Widget build(BuildContext context) {
    final raw = widget.raw;
    return Scaffold(appBar: AppBar(title: const Text('Check the table')),
      bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.all(16),
        child: FilledButton(onPressed: () {
          try { Navigator.of(context).pop(buildDataSet(raw, header)); }
          on FormatException catch (e) { setState(() { error = e.message; }); }
        }, child: const Text('Use this table')))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(raw.name, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text('Check the suggested header. Rows above a selected header are excluded. Choose “No header” to retain the first row as data.'),
        const SizedBox(height: 16),
        DropdownButtonFormField<int>(initialValue: header, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Header row'),
          items: [const DropdownMenuItem(value: -1, child: Text('No header — keep every row')),
            for (var i = 0; i < raw.rows.length && i < 20; i++)
              DropdownMenuItem(value: i, child: Text('Row ${i + 1}: ${raw.rows[i].join(' | ')}', overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() { header = v!; error = null; })),
        if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!, style: const TextStyle(color: Colors.red))),
        const SizedBox(height: 12),
        const Text('First 20 non-empty rows • swipe sideways for more columns'),
        for (var i = 0; i < raw.rows.length && i < 20; i++)
          Container(margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: i == header ? const Color(0xffd5ebe4) : Colors.white,
              borderRadius: BorderRadius.circular(8)),
            child: SingleChildScrollView(scrollDirection: Axis.horizontal,
              child: Text('${i + 1}  |  ${raw.rows[i].join('  |  ')}'))),
      ]));
  }
}
