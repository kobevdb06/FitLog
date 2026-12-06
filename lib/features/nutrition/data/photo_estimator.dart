import 'dart:convert';
import 'dart:typed_data';

import '../../../core/db/database.dart';
import '../../chat/data/ai_client.dart';
import '../../chat/domain/coach_budget.dart';
import '../domain/label_reading.dart';
import '../domain/photo_estimate.dart';

/// Asks Gemini to estimate a photo of a plate: one counted request with a
/// fixed question and the photo, and nothing else - no conversation, no
/// profile, no lookups (DECISIONS 324).
///
/// Everything that allows it is checked again at the moment of sending:
/// nutrition on, the photo agreed to, a key for Gemini, and the coach's day
/// limit not reached. A refusal sends nothing.
class PhotoEstimator {
  PhotoEstimator({
    required this.db,
    required this.newClient,
    required this.model,
    this.now = DateTime.now,
  });

  final AppDatabase db;

  /// A client that does not count by itself: [estimate] counts the one
  /// request, together with the check of the limit.
  final AiClient Function(String apiKey, CoachProvider provider) newClient;
  final String model;
  final DateTime Function() now;

  /// [jpeg] must already be scaled down and without metadata. [stillWanted]
  /// is asked right before the photo goes: a screen that was closed in the
  /// meantime sends nothing.
  Future<PhotoEstimate> estimate(
    Uint8List jpeg, {
    bool Function()? stillWanted,
  }) async => parsePhotoEstimate(
    await _ask(
      jpeg,
      system: kPhotoEstimatePrompt,
      question: 'Schat wat er op deze foto gegeten wordt.',
      stillWanted: stillWanted,
    ),
  );

  /// The nutrition table of a package, read: for a product Open Food Facts
  /// does not know (DECISIONS 329). The same checks and the same one
  /// counted request as an estimate.
  Future<LabelReading> readLabel(
    Uint8List jpeg, {
    bool Function()? stillWanted,
  }) async => parseLabel(
    await _ask(
      jpeg,
      system: kLabelPrompt,
      question: 'Lees de voedingswaarden op deze verpakking.',
      stillWanted: stillWanted,
    ),
  );

  /// One counted request with a fixed question and the photo; the answer's
  /// text.
  Future<String> _ask(
    Uint8List jpeg, {
    required String system,
    required String question,
    bool Function()? stillWanted,
  }) async {
    final (key, provider) = await db.transaction(() async {
      final settings = await db.settingsDao.getSettings();
      if (!settings.trackNutrition) {
        throw const PhotoEstimateException('Voeding staat uit.');
      }
      if (!settings.nutritionPhotoOk) {
        throw const PhotoEstimateException(
          'Je gaf nog geen toestemming om een foto te laten schatten.',
        );
      }
      final key = settings.anthropicApiKey;
      if (key == null || key.isEmpty) {
        throw const PhotoEstimateException(
          'Een schatting vraagt een sleutel van de coach.',
        );
      }
      // The service as the coach picks it (coachProvider in chat_providers).
      final chosen = CoachProvider.fromWire(settings.chatProvider);
      final provider = chosen != null && kOfferedProviders.contains(chosen)
          ? chosen
          : kOfferedProviders.first;
      if (provider != CoachProvider.gemini) {
        throw const PhotoEstimateException(
          'Een schatting werkt alleen met een sleutel van Google.',
        );
      }
      final limit = settings.coachDailyLimit ?? kDefaultDailyLimit;
      final spent = await db.chatDao.usageSince(coachDayStart(now(), provider));
      if (limit > 0 && spent.requests >= limit) {
        throw const PhotoEstimateException(
          'De daglimiet van de coach is op. Morgen kan het weer.',
        );
      }
      if (stillWanted != null && !stillWanted()) {
        throw const PhotoEstimateException('Gestopt.');
      }
      // Counted before it goes: one that then fails, still counts.
      await db.chatDao.noteRequest(now());
      return (key, provider);
    });

    // And once more right before it goes: the screen may have closed while
    // the request was being counted.
    if (stillWanted != null && !stillWanted()) {
      throw const PhotoEstimateException('Gestopt.');
    }
    final client = newClient(key, provider);
    try {
      final reply = await client.send(
        system: system,
        messages: [
          CoachMessage.user(
            question,
            images: [CoachImage(base64: base64Encode(jpeg))],
          ),
        ],
        tools: const [],
        model: model,
        maxTokens: 2048,
      );
      if (reply.cutOff || reply.text.trim().isEmpty) {
        throw const PhotoEstimateException(
          'Gemini kon hier geen schatting van maken. Probeer een andere '
          'foto, of voeg het zelf toe.',
        );
      }
      return reply.text;
    } on CoachException catch (e) {
      throw PhotoEstimateException(e.message);
    } finally {
      client.close();
    }
  }
}
