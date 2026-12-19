import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/banks.dart';
import '../../shared/async_value_view.dart';
import '../study/study_providers.dart';
import 'bank_providers.dart';

/// Lists installed question banks; imports and removes the user's own.
class BanksScreen extends ConsumerStatefulWidget {
  const BanksScreen({super.key});

  @override
  ConsumerState<BanksScreen> createState() => _BanksScreenState();
}

class _BanksScreenState extends ConsumerState<BanksScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final banks = ref.watch(installedBanksProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Question banks')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _import,
        icon: _busy
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.file_upload_outlined),
        label: const Text('Import'),
      ),
      body: SafeArea(
        child: AsyncValueView(
          value: banks,
          onRetry: () => ref.invalidate(installedBanksProvider),
          data: (banks) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Text(
                'Import your own banks as .json or .md files. '
                'See docs/bank-format.md in the project for the format.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              for (final bank in banks)
                _BankCard(bank: bank, onRemove: () => _remove(bank)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _import() async {
    try {
      final picked = await ref.read(bankFilePickerProvider)();
      if (picked == null || !mounted) return;
      final repo = ref.read(bankRepositoryProvider);
      final preview = await _whileBusy(
        () async => repo.previewImport(await readBankFile(picked)),
      );
      if (!mounted) return;
      if (preview.unchanged) {
        _snack('"${preview.courseTitle}" is already up to date.');
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => _ConfirmImportDialog(preview: preview),
      );
      if (confirmed != true) return;
      await _whileBusy(() => repo.import(preview));
      _refresh();
      _snack('Imported "${preview.courseTitle}".');
    } on BankFormatException catch (e) {
      await _showProblems(e);
    } on BankConflictException catch (e) {
      await _showMessage("Can't import this bank", e.message);
    } on BankFileException catch (e) {
      await _showMessage("Can't import this file", e.message);
    }
  }

  /// Shows progress on the Import button while [work] runs.
  Future<T> _whileBusy<T>(Future<T> Function() work) async {
    setState(() => _busy = true);
    try {
      return await work();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(InstalledBank bank) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove "${bank.courseTitle}"?'),
        content: const Text(
          'Its questions and bookmarks are deleted from this device. '
          'Your answer history is kept and returns if you import the bank '
          'again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(bankRepositoryProvider).removeImported(bank.courseId);
      _refresh();
      _snack('Removed "${bank.courseTitle}".');
    } on BankConflictException catch (e) {
      await _showMessage("Can't remove this bank", e.message);
    }
  }

  void _refresh() {
    ref
      ..invalidate(installedBanksProvider)
      ..invalidate(tracksWithCoursesProvider);
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showMessage(String title, String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _showProblems(BankFormatException e) async {
    if (!mounted) return;
    const shown = 50;
    final issues = e.issues.take(shown).toList();
    final hidden = e.issues.length - issues.length;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Can't import ${e.source}"),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                e.issues.length == 1
                    ? 'Fix this problem and try again:'
                    : 'Fix these ${e.issues.length} problems and try again:',
              ),
              const SizedBox(height: 8),
              for (final issue in issues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: SelectableText(
                    issue,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (hidden > 0) Text('…and $hidden more.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _BankCard extends StatelessWidget {
  const _BankCard({required this.bank, required this.onRemove});

  final InstalledBank bank;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = MaterialLocalizations.of(context)
        .formatMediumDate(bank.importedAt.toLocal());
    final details = [
      switch (bank.origin) {
        BankOrigin.bundled => 'Built in',
        BankOrigin.imported => 'Imported ${bank.sourceName ?? ''} on $date',
      },
      '${bank.topicCount} ${bank.topicCount == 1 ? 'topic' : 'topics'}',
      '${bank.questionCount} '
          '${bank.questionCount == 1 ? 'question' : 'questions'}',
      if (bank.draftCount > 0) '${bank.draftCount} not reviewed yet',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(bank.courseTitle, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    bank.trackTitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(details.join(' · '), style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            if (bank.origin == BankOrigin.imported)
              IconButton(
                tooltip: 'Remove ${bank.courseTitle}',
                icon: const Icon(Icons.delete_outline),
                onPressed: onRemove,
              ),
          ],
        ),
      ),
    );
  }
}

class _ConfirmImportDialog extends StatelessWidget {
  const _ConfirmImportDialog({required this.preview});

  final BankImportPreview preview;

  @override
  Widget build(BuildContext context) {
    final p = preview;
    return AlertDialog(
      title: Text(
        p.replacesExisting
            ? 'Update "${p.courseTitle}"?'
            : 'Import "${p.courseTitle}"?',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${p.trackTitle} · ${p.topicCount} '
            '${p.topicCount == 1 ? 'topic' : 'topics'} · '
            '${p.questionCount} '
            '${p.questionCount == 1 ? 'question' : 'questions'}',
          ),
          if (p.draftCount > 0) ...[
            const SizedBox(height: 8),
            Text(
              '${p.draftCount} ${p.draftCount == 1 ? 'is' : 'are'} marked as '
              'not reviewed yet.',
            ),
          ],
          if (p.replacesExisting) ...[
            const SizedBox(height: 8),
            const Text(
              'This replaces the version you imported before. Questions that '
              'keep their ids keep their history.',
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(p.replacesExisting ? 'Update' : 'Import'),
        ),
      ],
    );
  }
}
