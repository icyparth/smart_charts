import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data_engine.dart';
import '../state/chart_state.dart';
import 'chart_controls.dart';
import 'chart_view.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool busy = false;
  bool chartInteracting = false;
  String? error;

  Future<void> importFile() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'tsv'],
        withData: true,
      );
      if (result == null) return; // The user cancelled the picker.
      final file = result.files.single;
      if (file.bytes == null) {
        throw const FormatException(
          'Could not read this file. Please try again.',
        );
      }
      // Parse away from the UI thread on mobile, then display the chart directly.
      final data = await compute(
        importDataSet,
        ImportRequest(file.bytes!, file.name),
      );
      if (!mounted) return;
      ref.read(chartProvider.notifier).load(data);
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message.toString());
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Could not import this file. Check that it is a valid CSV or TSV and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chartProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Charts'),
        centerTitle: true,
        actions: [
          if (state != null)
            IconButton(
              tooltip: 'Upload another file',
              onPressed: busy ? null : importFile,
              icon: const Icon(Icons.upload_file),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Expanded(
              child: state == null
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.insert_chart_outlined_rounded,
                              size: 72,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Upload a file to see the chart.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            FilledButton.icon(
                              onPressed: busy ? null : importFile,
                              icon: const Icon(Icons.upload_file),
                              label: Text(busy ? 'Uploading…' : 'Upload file'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      physics: chartInteracting
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text(
                          state.data.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (state.ys.isNotEmpty)
                          ChartView(
                            state: state,
                            onInteractionChanged: (active) {
                              if (chartInteracting != active) {
                                setState(() => chartInteracting = active);
                              }
                            },
                          )
                        else
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 32),
                          ),
                        const SizedBox(height: 16),
                        // All selection controls live on this page, below the chart.
                        ChartControls(key: ObjectKey(state.data)),
                        if (state.data.warnings.isNotEmpty)
                          ExpansionTile(
                            title: const Text('Import notes'),
                            children: state.data.warnings
                                .map((note) => ListTile(title: Text(note)))
                                .toList(),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
