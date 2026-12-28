import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/common.dart';
import '../../chat/data/links.dart';
import '../../chat/presentation/chat_providers.dart';

/// Version, licences, sources, and the promise that nothing leaves the device.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  /// Kept in step with `version:` in pubspec.yaml.
  static const String appVersion = '1.86.0';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final opener = ref.watch(linkOpenerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Over FitLog')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          const Center(child: FitLogLogo(size: 64)),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Text(
              'Versie $appVersion',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const InfoBanner(
            icon: Icons.wifi_off,
            message:
                'FitLog verzendt geen gegevens. Geen account, geen server, '
                'geen analytics, geen synchronisatie, geen back-up in de '
                'cloud.',
          ),
          const SizedBox(height: AppSpacing.md),
          const InfoBanner(
            icon: Icons.chat_bubble_outline,
            message:
                'Er zijn twee uitzonderingen, en die staan allebei uit. De '
                'AI-coach werkt pas als je zelf een API-sleutel invult bij '
                'Google AI Studio. Dan gaat je vraag naar Google, samen met '
                'wat de coach in je logboek opvraagt om te antwoorden — de '
                'app toont per antwoord wat dat was. Een foto die je bij '
                'Voeding laat schatten, gaat ook naar Google. '
                'Houd je je voeding bij en zet je Producten online opzoeken '
                'aan, dan gaat een barcode of zoekterm naar Open Food Facts, '
                'zoals je ze typt, met je IP-adres en de naam en versie van '
                'de app: geen account, geen gewicht, niets van wat je at. '
                'Zonder sleutel en zonder die schakelaar opent de app geen '
                'enkele verbinding, en er is precies één bestand in de code '
                'dat dat überhaupt kan.',
          ),
          const SizedBox(height: AppSpacing.md),
          const InfoBanner(
            icon: Icons.restaurant_outlined,
            message:
                'Productgegevens van Open Food Facts vallen onder de Open '
                'Database License (ODbL). Ze zijn door vrijwilligers ingevoerd en niet altijd '
                'juist.\nBasisproducten: USDA FoodData Central (publiek domein)',
          ),
          const SizedBox(height: AppSpacing.md),
          const InfoBanner(
            icon: Icons.qr_code_scanner,
            message:
                'De QR-scanner werkt op het toestel zelf; het model zit in de '
                'app en wordt niet opgehaald. Hij brengt wel twee permissies '
                'mee: CAMERA om te scannen, en ACCESS_NETWORK_STATE, waarmee '
                'alleen te zien is óf er een verbinding is. Het scannen zelf '
                'gebruikt geen internet.',
          ),
          const SectionHeader(
            'Waar je gegevens staan',
            padding: EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
          ),
          Text(
            'Alles staat in een SQLCipher-database op dit toestel. De sleutel '
            'wordt bewaard in de Keystore (Android) of de Keychain (iOS) en '
            'is versleuteld met een sleutel die met Argon2id uit je pincode '
            'wordt afgeleid. Foto\'s staan in de privémap van de app, niet in '
            'je camerarol.',
            style: theme.textTheme.bodyMedium,
          ),
          const SectionHeader(
            'Oefeningen',
            padding: EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
          ),
          Text(
            'De catalogus komt uit free-exercise-db '
            '(github.com/yuhonas/free-exercise-db), vrijgegeven onder de '
            'Unlicense en dus publiek domein. De oefeningsnamen zijn in het '
            'Engels gelaten omdat die in de zaal ingeburgerd zijn; de '
            'spiergroepen, de materiaalnamen en de uitleg zijn vertaald.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Ook de illustraties komen uit die dataset: per oefening de start- '
            'en eindpositie, hier verkleind en samengevoegd tot een animatie '
            'van twee beelden. Ze zitten in de app zelf, dus er wordt niets '
            'opgehaald terwijl je traint.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          // The whole of it, with Health Connect and the coach, on the site.
          if (opener != null) ...[
            OutlinedButton.icon(
              onPressed: () => opener.openOver(kPrivacyUrl),
              icon: const Icon(Icons.privacy_tip_outlined),
              label: const Text('Privacyverklaring'),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          OutlinedButton.icon(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: 'FitLog',
              applicationVersion: appVersion,
              applicationLegalese: 'Oefeningen: free-exercise-db (Unlicense).',
            ),
            icon: const Icon(Icons.description_outlined),
            label: const Text('Licenties van gebruikte pakketten'),
          ),
          const SizedBox(height: AppSpacing.xxl),
        ],
      ),
    );
  }
}
