import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../settings/presentation/about_screen.dart';
import '../data/ai_client.dart';

part 'food_lookup_provider.g.dart';

/// Makes a [FoodLookup] for one lookup; whoever asks closes it. Here, next
/// to the coach's client, because it lives in the same one network file -
/// and so a test can hand in one that never leaves the machine
/// (DECISIONS 320).
@Riverpod(keepAlive: true)
FoodLookup Function() foodLookupFactory(Ref ref) =>
    () => FoodLookup(appVersion: AboutScreen.appVersion);
