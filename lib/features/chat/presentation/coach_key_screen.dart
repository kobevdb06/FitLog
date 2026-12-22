import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/app/app_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/rows.dart';
import '../../../routing/routes.dart';
import '../data/ai_client.dart';
import '../data/links.dart';
import 'chat_providers.dart';

/// Switching the coach on, a step at a time: what it is and what it costs
/// you, fetching a free key from Google, pasting it - tested before it is
/// kept.
///
/// There is no way to hand a key over without the user: Google gives it to
/// them, not to an app. So the flow is about the few taps in between -
/// knowing why, finding the page, getting back, pasting - and each of them
/// is a screen of its own.
class CoachKeyScreen extends ConsumerStatefulWidget {
  const CoachKeyScreen({super.key, this.pasteFirst = false});

  /// Straight to pasting: for a key that was refused, or one being replaced.
  final bool pasteFirst;

  @override
  ConsumerState<CoachKeyScreen> createState() => _CoachKeyScreenState();
}

enum _Step { why, fetch, paste, done }

class _CoachKeyScreenState extends ConsumerState<CoachKeyScreen>
    with WidgetsBindingObserver {
  late _Step _step = widget.pasteFirst ? _Step.paste : _Step.why;
  final _field = TextEditingController();
  var _obscured = true;
  var _busy = false;
  String? _failure;

  /// Whether there is text on the clipboard - asked without reading it, so
  /// Android shows no notice. What it is, is read only when the user taps
  /// Plak.
  var _clipboardHasText = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_step == _Step.paste) _lookAtClipboard();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _field.dispose();
    super.dispose();
  }

  /// Back from AI Studio, with a key copied, most likely.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _step == _Step.paste) {
      _lookAtClipboard();
    }
  }

  Future<void> _lookAtClipboard() async {
    final has = await Clipboard.hasStrings();
    if (mounted) setState(() => _clipboardHasText = has);
  }

  void _go(_Step step) {
    setState(() {
      _step = step;
      _failure = null;
    });
    if (step == _Step.paste) _lookAtClipboard();
  }

  Future<void> _fetch() async {
    final opener = ref.read(linkOpenerProvider);
    // Already on the paste step when the user comes back.
    _go(_Step.paste);
    if (opener == null) return;
    final opened = await opener.openOver(kAiStudioKeyUrl);
    if (!opened && mounted) {
      setState(
        () => _failure =
            'Er is geen browser om AI Studio te openen. Ga op een computer of '
            'in je browser naar aistudio.google.com/apikey.',
      );
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      setState(() => _failure = 'Er staat geen tekst op je klembord.');
      return;
    }
    setState(() {
      _field.text = text;
      _failure = null;
      _clipboardHasText = false;
    });
  }

  Future<void> _testAndKeep() async {
    // A key never has a space in it; one that was copied with a line break
    // around it, or split over two lines, is still the same key.
    final key = _field.text.replaceAll(RegExp(r'\s'), '');
    if (key.isEmpty) {
      setState(() => _failure = 'Plak of typ eerst je sleutel.');
      return;
    }
    // A key that unmistakably belongs to another service is said to be one,
    // rather than sent off to come back as a refusal that explains nothing.
    final belongsTo = CoachProvider.forKey(key);
    if (!kOfferedProviders.contains(belongsTo)) {
      setState(
        () => _failure =
            'Dat lijkt een sleutel van ${belongsTo.label}. De coach werkt '
            'alleen met een sleutel van Google AI Studio.',
      );
      return;
    }

    setState(() {
      _busy = true;
      _failure = null;
    });
    final failure = await ref
        .read(coachControllerProvider.notifier)
        .checkKey(key);
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        _busy = false;
        _failure = failure.badKey
            ? 'Deze sleutel werkt niet. Kijk of je hem helemaal kopieerde, of '
                  'maak in AI Studio een nieuwe.'
            : failure.message;
      });
      return;
    }

    await ref.read(databaseProvider).settingsDao.setApiKey(key);
    if (!mounted) return;
    setState(() => _busy = false);
    _go(_Step.done);
  }

  @override
  Widget build(BuildContext context) {
    final first = widget.pasteFirst ? _Step.paste : _Step.why;
    final number = _step.index + 1;

    return PopScope(
      // Back goes a step back, until the step this was opened on.
      canPop: _step == first || _step == _Step.done,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_Step.values[_step.index - 1]);
      },
      child: Scaffold(
        appBar: _step == _Step.done
            ? null
            : AppBar(title: const Text('Coach aanzetten')),
        body: SafeArea(
          child: switch (_step) {
            _Step.why => _Why(step: number, onNext: () => _go(_Step.fetch)),
            _Step.fetch => _Fetch(
              step: number,
              onFetch: _fetch,
              onHaveOne: () => _go(_Step.paste),
            ),
            _Step.paste => _Paste(
              step: number,
              field: _field,
              obscured: _obscured,
              onToggleObscured: () => setState(() => _obscured = !_obscured),
              busy: _busy,
              failure: _failure,
              clipboardHasText: _clipboardHasText,
              onPaste: _paste,
              onTest: _testAndKeep,
            ),
            _Step.done => const _Done(),
          },
        ),
      ),
    );
  }
}

/// One step: where you are, a title and a few words, what is about it, and
/// at the bottom of the screen the button that goes on.
class _StepPage extends StatelessWidget {
  const _StepPage({
    required this.title,
    required this.text,
    required this.children,
    required this.buttons,
    this.step,
    this.above,
  });

  final int? step;
  final Widget? above;
  final String title;
  final String text;
  final List<Widget> children;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (step case final step?) StepBars(step: step, of: 3),
                    ?above,
                    const SizedBox(height: AppSpacing.lg),
                    PageTitle(title),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      text,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              ...children,
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: buttons,
          ),
        ),
      ],
    );
  }
}

/// A row in a card of a step: a sign, and what it says.
class _Point extends StatelessWidget {
  const _Point({required this.sign, required this.text, this.title});

  final Widget sign;
  final String? title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: title == null
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          sign,
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: title == null
                ? Text(text, style: theme.textTheme.bodyMedium)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title!, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        text,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// What the coach is, and what it costs you - in money and in what leaves
/// the phone.
class _Why extends ConsumerWidget {
  const _Why({required this.step, required this.onNext});

  final int step;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opener = ref.watch(linkOpenerProvider);
    Widget sign(IconData icon) => Icon(
      icon,
      size: 22,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );

    return _StepPage(
      step: step,
      title: 'Je eigen, gratis coach',
      text:
          'De coach praat met Gemini van Google, met een gratis sleutel van '
          'jezelf. Die maak je in een paar tikken.',
      buttons: [FilledButton(onPressed: onNext, child: const Text('Volgende'))],
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _Point(
                sign: sign(Icons.check),
                title: 'Geen abonnement',
                text: 'FitLog heeft geen account en geen server.',
              ),
              const Divider(height: 1),
              _Point(
                sign: sign(Icons.arrow_forward),
                title: 'Wat naar Google gaat',
                text:
                    'Je vraag, en wat de coach in je logboek opzoekt om te '
                    'antwoorden.',
              ),
              const Divider(height: 1),
              _Point(
                sign: sign(Icons.shield_outlined),
                title: 'Goed om te weten',
                text:
                    'Met een gratis sleutel mag Google dit gebruiken om zijn '
                    'producten te verbeteren. Mensen kunnen het daarvoor '
                    'lezen.',
              ),
            ],
          ),
        ),
        if (opener != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => opener.open(kGeminiTermsUrl),
              child: const Text('Voorwaarden van Google'),
            ),
          ),
      ],
    );
  }
}

/// Fetching the key: three things to do on Google's page, and the button
/// that opens it.
///
/// Said without the names of Google's buttons: those change.
class _Fetch extends StatelessWidget {
  const _Fetch({
    required this.step,
    required this.onFetch,
    required this.onHaveOne,
  });

  final int step;
  final VoidCallback onFetch;
  final VoidCallback onHaveOne;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _StepPage(
      step: step,
      title: 'Haal je sleutel',
      text: 'De knop opent Google AI Studio. Daar doe je dit:',
      buttons: [
        FilledButton(
          onPressed: onFetch,
          child: const Text('Haal mijn gratis sleutel'),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: theme.colorScheme.onSurface,
          ),
          onPressed: onHaveOne,
          child: const Text('Ik heb al een sleutel'),
        ),
      ],
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, text) in const [
                'Log in met je Google-account.',
                'Meestal staat er al een sleutel klaar. Zo niet, maak er een '
                    'aan.',
                'Kopieer de sleutel en kom terug naar FitLog.',
              ].indexed) ...[
                if (i > 0) const Divider(height: 1),
                _Point(
                  sign: CircleAvatar(
                    radius: 16,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    child: Text(
                      '${i + 1}',
                      textScaler: TextScaler.noScaling,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  text: text,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Pasting the key, and testing it before it is kept.
class _Paste extends StatelessWidget {
  const _Paste({
    required this.step,
    required this.field,
    required this.obscured,
    required this.onToggleObscured,
    required this.busy,
    required this.failure,
    required this.clipboardHasText,
    required this.onPaste,
    required this.onTest,
  });

  final int step;
  final TextEditingController field;
  final bool obscured;
  final VoidCallback onToggleObscured;
  final bool busy;
  final String? failure;
  final bool clipboardHasText;
  final VoidCallback onPaste;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _StepPage(
      step: step,
      title: 'Plak je sleutel',
      text:
          'FitLog test hem meteen en bewaart hem pas als hij werkt, '
          'versleuteld achter je pincode.',
      buttons: [
        FilledButton(
          onPressed: busy ? null : onTest,
          child: Text(busy ? 'Testen…' : 'Testen en bewaren'),
        ),
      ],
      children: [
        TextField(
          controller: field,
          obscureText: obscured,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'API-sleutel',
            suffixIcon: IconButton(
              tooltip: obscured ? 'Tonen' : 'Verbergen',
              onPressed: onToggleObscured,
              icon: Icon(
                obscured
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                clipboardHasText ? 'Er staat iets op je klembord' : '',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            // Quiet: the step that counts is Testen en bewaren.
            OutlinedButton(
              onPressed: busy ? null : onPaste,
              child: const Text('Plakken'),
            ),
          ],
        ),
        if (failure != null)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              failure!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.dangerOf(context),
              ),
            ),
          ),
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const _Done();

  @override
  Widget build(BuildContext context) {
    return _StepPage(
      above: Padding(
        padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * 0.16),
        child: CircleAvatar(
          radius: 32,
          backgroundColor: AppColors.successOf(context),
          child: Icon(
            Icons.check,
            size: 32,
            color: AppColors.onSuccessOf(context),
          ),
        ),
      ),
      title: 'Je coach staat aan',
      text:
          'Vraag hem alles over trainen, herstel en deze app. Onder elk '
          'antwoord staat wat hij in je logboek bekeek.',
      buttons: [
        FilledButton(
          onPressed: () => context.go(Routes.chat),
          child: const Text('Stel je eerste vraag'),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Klaar'),
        ),
      ],
      children: const [],
    );
  }
}
