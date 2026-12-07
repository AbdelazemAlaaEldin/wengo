/// Data the AI Assistant screens use. Every field below comes from the
/// backend response of POST /api/ai/chat; nothing is invented here.

/// One outing as the backend returns it in `cards[]`.
class OutingCard {
  const OutingCard({
    required this.postId,
    required this.title,
    required this.placeName,
    required this.city,
    required this.costPerPerson,
    required this.totalCost,
    required this.numberOfPeople,
    required this.vibes,
    required this.visitorsAverageRating,
    required this.ratingsCount,
    required this.authorRating,
    required this.isKidFriendly,
    required this.coverPhotoUrl,
  });

  final String postId;
  final String title;
  final String placeName;
  final String? city;
  final int costPerPerson;
  final int totalCost;
  final int numberOfPeople;
  final List<String> vibes;
  final int visitorsAverageRating;
  final int ratingsCount;
  final int authorRating;
  final bool isKidFriendly;

  /// Null when the outing has no photo yet (the seeded test data has none).
  final String? coverPhotoUrl;

  factory OutingCard.fromJson(Map<String, dynamic> json) {
    int asInt(Object? value) {
      if (value is num) return value.round();
      return int.tryParse('$value') ?? 0;
    }

    final Object? cover = json['coverPhotoUrl'];
    final String? coverUrl = cover is String && cover.trim().isNotEmpty
        ? cover.trim()
        : null;
    final Object? city = json['city'];
    final List<String> vibes = (json['vibes'] as List<dynamic>? ?? <dynamic>[])
        .map((Object? v) => '$v')
        .toList(growable: false);

    return OutingCard(
      postId: '${json['postId'] ?? ''}',
      title: '${json['title'] ?? ''}',
      placeName: '${json['placeName'] ?? ''}',
      city: city == null ? null : '$city',
      costPerPerson: asInt(json['costPerPerson']),
      totalCost: asInt(json['totalCost']),
      numberOfPeople: asInt(json['numberOfPeople']),
      vibes: vibes,
      visitorsAverageRating: asInt(json['visitorsAverageRating']),
      ratingsCount: asInt(json['ratingsCount']),
      authorRating: asInt(json['authorRating']),
      isKidFriendly: json['isKidFriendly'] == true,
      coverPhotoUrl: coverUrl,
    );
  }
}

/// One stop of a day plan, exactly as the backend returns it inside
/// `itineraries[].steps[]`. The words come from the itinerary document, so an
/// Arabic stop stays Arabic inside an English plan.
class ItineraryStop {
  const ItineraryStop({
    required this.order,
    required this.place,
    required this.time,
    required this.cost,
    required this.description,
  });

  final int order;
  final String place;

  /// The stored visit time, a short string such as "09:30".
  final String time;
  final int cost;
  final String description;

  factory ItineraryStop.fromJson(Map<String, dynamic> json) {
    int asInt(Object? value) {
      if (value is num) return value.round();
      return int.tryParse('$value') ?? 0;
    }

    return ItineraryStop(
      order: asInt(json['order']),
      place: '${json['place'] ?? ''}',
      time: '${json['time'] ?? ''}',
      cost: asInt(json['cost']),
      description: '${json['description'] ?? ''}',
    );
  }
}

/// One day plan as the backend returns it in `itineraries[]`: a title, a city, a
/// total, and the stops in order.
class ItineraryCard {
  const ItineraryCard({
    required this.itineraryId,
    required this.title,
    required this.city,
    required this.totalCost,
    required this.steps,
  });

  final String itineraryId;
  final String title;
  final String? city;
  final int totalCost;
  final List<ItineraryStop> steps;

  factory ItineraryCard.fromJson(Map<String, dynamic> json) {
    int asInt(Object? value) {
      if (value is num) return value.round();
      return int.tryParse('$value') ?? 0;
    }

    final Object? city = json['city'];
    final List<dynamic> rawSteps =
        json['steps'] as List<dynamic>? ?? <dynamic>[];

    return ItineraryCard(
      itineraryId: '${json['itineraryId'] ?? ''}',
      title: '${json['title'] ?? ''}',
      city: city == null ? null : '$city',
      totalCost: asInt(json['totalCost']),
      steps: rawSteps
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (Map<dynamic, dynamic> e) =>
                ItineraryStop.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
    );
  }
}

/// The daily counter: how many messages the user has used today.
class AiUsage {
  const AiUsage({
    required this.used,
    required this.limit,
    required this.remaining,
  });

  final int used;
  final int limit;
  final int remaining;

  /// Before the server has answered, nothing is known: limit 0 means "unknown",
  /// and the header shows no number until a real usage arrives.
  static const AiUsage empty = AiUsage(used: 0, limit: 0, remaining: 0);

  /// True once the backend has reported a real limit.
  bool get isKnown => limit > 0;

  factory AiUsage.fromJson(Map<String, dynamic>? json) {
    if (json == null) return AiUsage.empty;
    int asInt(Object? value, int fallback) {
      if (value is num) return value.round();
      return int.tryParse('$value') ?? fallback;
    }

    final int limit = asInt(json['limit'], 0);
    final int used = asInt(json['used'], 0);
    final int remaining = asInt(json['remaining'], limit - used);
    return AiUsage(
      used: used,
      limit: limit,
      remaining: remaining < 0 ? 0 : remaining,
    );
  }
}

enum ChatRole { user, assistant }

/// One bubble in the conversation.
class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    this.cards = const <OutingCard>[],
    this.itineraries = const <ItineraryCard>[],
    this.isLimit = false,
    this.isError = false,
  });

  final ChatRole role;
  final String text;
  final List<OutingCard> cards;

  /// Day plans that came back with this answer, drawn as cards under the bubble.
  final List<ItineraryCard> itineraries;

  /// True for the daily-limit bubble, which is tinted like the reference app.
  final bool isLimit;

  /// True when the text is a client-side error, not something the assistant said.
  final bool isError;
}

/// A successful answer from POST /api/ai/chat.
class AiChatResponse {
  const AiChatResponse({
    required this.chatId,
    required this.reply,
    required this.cards,
    required this.itineraries,
    required this.usage,
  });

  final String chatId;
  final String reply;
  final List<OutingCard> cards;
  final List<ItineraryCard> itineraries;
  final AiUsage usage;

  factory AiChatResponse.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawCards =
        json['cards'] as List<dynamic>? ?? <dynamic>[];
    final List<dynamic> rawItineraries =
        json['itineraries'] as List<dynamic>? ?? <dynamic>[];
    return AiChatResponse(
      chatId: '${json['chatId'] ?? ''}',
      reply: '${json['reply'] ?? ''}',
      cards: rawCards
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (Map<dynamic, dynamic> e) =>
                OutingCard.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
      itineraries: rawItineraries
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (Map<dynamic, dynamic> e) =>
                ItineraryCard.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(growable: false),
      usage: AiUsage.fromJson(json['usage'] as Map<String, dynamic>?),
    );
  }
}

/// Any non-200 answer from the backend, in a shape the UI can show.
class AiApiException implements Exception {
  AiApiException(this.statusCode, this.code, this.message);

  final int statusCode;
  final String code;
  final String message;

  @override
  String toString() => 'AiApiException($statusCode, $code): $message';
}

/// HTTP 429: the user used every message allowed for today.
class DailyLimitException extends AiApiException {
  DailyLimitException(this.usage, String message)
    : super(429, 'daily_limit_reached', message);

  final AiUsage usage;
}
