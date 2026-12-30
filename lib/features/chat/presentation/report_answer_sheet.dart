import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/dialogs.dart';
import '../../settings/presentation/about_screen.dart';
import '../domain/answer_report.dart';
import 'chat_providers.dart';

/// Reporting a coach answer to the maker, from where it was read.
///
/// Google Play asks an app that writes with AI for a way to flag what it
/// wrote without going elsewhere to find out how. The flag is made here: the
/// reason, a note, and the answer itself are put together in the app. The
/// mail app only carries it, with every word visible before it goes
/// (DECISIONS 211).
Future<void> showReportAnswer(
  BuildContext context, {
  required String answer,
  required DateTime answeredAt,
  String? question,
}) => showAppSheet<void>(
  context: context,
  title: 'Wat is er mis?',
  large: true,
  note: const Text('Laat het de maker van FitLog weten.'),
  builder: (context) =>
      _ReportAnswer(answer: answer, answeredAt: answeredAt, question: question),
);

class _ReportAnswer extends ConsumerStatefulWidget {
  const _ReportAnswer({
    required this.answer,
    required this.answeredAt,
    this.question,
  });

  final String answer;
  final DateTime answeredAt;
  final String? question;

  @override
  ConsumerState<_ReportAnswer> createState() => _ReportAnswerState();
}

class _ReportAnswerState extends ConsumerState<_ReportAnswer> {
  final _note = TextEditingController();
  ReportReason? _reason;

  /// No mail app took it, so the report went on the clipboard instead. Said
  /// here rather than in a snackbar, which would sit behind this sheet.
  bool _copied = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final report = AnswerReport(
      reason: _reason!,
      note: _note.text,
      question: widget.question,
      answer: widget.answer,
      answeredAt: widget.answeredAt,
      version: AboutScreen.appVersion,
    );
    final opener = ref.read(linkOpenerProvider);
    final opened = opener != null && await opener.open(report.mailto);
    if (!mounted) return;
    if (opened) {
      Navigator.of(context).pop();
      return;
    }
    await Clipboard.setData(
      ClipboardData(text: '${report.subject}\n\n${report.body}'),
    );
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final reason in ReportReason.values)
          OptionRow(
            title: reason.label,
            selected: reason == _reason,
            onTap: () => setState(() => _reason = reason),
          ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _note,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Toelichting, mag leeg',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Je mail-app opent met de reden, je vraag en dit antwoord erin, '
                'aan $kReportAddress. Er gaat niets weg tot jij het verstuurt.',
                style: quiet,
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                onPressed: _reason == null ? null : _send,
                icon: const Icon(Icons.mail_outline),
                label: const Text('E-mail opstellen'),
              ),
              if (_copied) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Er is geen mail-app die dit opent. Het verslag staat op je '
                  'klembord: plak het in een e-mail aan $kReportAddress.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
