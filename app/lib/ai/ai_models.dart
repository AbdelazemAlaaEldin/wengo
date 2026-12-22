/// Data the AI Guide screens use. Every field below comes from the
/// backend response of POST /api/ai/chat; nothing is invented here.
library;

/// One outing as the backend returns it in `cards[]`.
class OutingCard {
  const OutingCard({
    required this.postId,
    required this.title,
    required this.placeName,
    required this.city,
    required this.costPerPerson,
    required this.vibes,
    required this.visitorsAverageRating,
    required this.ratingsCount,
    required this.isKidFriendly,
    required this.coverPhotoUrl,
    this.duration,
    this.bestTime,
    this.placePageLink,
    this.costs = const <Map<String, dynamic>>[],
    this.photos = const <String>[],
  });

  final String postId;
  final String title;
  final String placeName;
  final String? city;
  final int costPerPerson;
  final List<String> vibes;
  final int visitorsAverageRating;
  final int ratingsCount;
  final bool isKidFriendly;

  /// Null when the outing has no photo yet (the seeded test data has none).
  final String? coverPhotoUrl;
  final String? duration;
  final String? bestTime;
  final String? placePageLink;
  final List<Map<String, dynamic>> costs;
  final List<String> photos;

  /// Compatibility for older screens (place_detail_screen): the agreed
  /// model stores costPerPerson directly, there is no total cost.
  @Deprecated('Use costPerPerson')
  int get totalCost {
    if (costs.isEmpty) return costPerPerson;
    var sum = 0;
    for (final c in costs) {
      final a = c['amount'];
      if (a is num) sum += a.round();
    }
    return sum > 0 ? sum : costPerPerson;
  }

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
      vibes: vibes,
      visitorsAverageRating: asInt(json['visitorsAverageRating']),
      ratingsCount: asInt(json['ratingsCount']),
      isKidFriendly: json['isKidFriendly'] == true,
      coverPhotoUrl: coverUrl,
      duration: json['duration']?.toString(),
      bestTime: json['bestTime']?.toString(),
      placePageLink: json['placePageLink']?.toString(),
      costs: (json['costs'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false),
      photos: (json['photos'] as List<dynamic>? ?? <dynamic>[])
          .map((Object? v) => '$v')
          .toList(growable: false),
    );
  }
}


/// One stop inside an itinerary (embedded steps[]).
class ItineraryStop {
  const ItineraryStop({
    this.dayNumber = 1,
    this.stepOrder = 0,
    this.placeName = '',
    this.outingPostId,
    this.arrivalTime,
    this.duration,
    this.cost = 0,
    this.description = '',
  });
  final int dayNumber;
  final int stepOrder;
  final String placeName;
  final String? outingPostId;
  final String? arrivalTime;
  final String? duration;
  final int cost;
  final String description;
  // Aliases used by older widgets / backend card shape.
  int get order => stepOrder;
  String get place => placeName;
  String get time => arrivalTime ?? '';
  String get note => description;
  factory ItineraryStop.fromJson(Map<String, dynamic> json) {
    int asInt(Object? v) => v is num ? v.round() : int.tryParse('$v') ?? 0;
    return ItineraryStop(
      dayNumber: asInt(json['dayNumber']) == 0 ? 1 : asInt(json['dayNumber']),
      stepOrder: asInt(json['stepOrder'] ?? json['order']),
      placeName: '${json['placeName'] ?? json['place'] ?? ''}',
      outingPostId: json['outingPostId']?.toString(),
      arrivalTime: (json['arrivalTime'] ?? json['time'])?.toString(),
      duration: json['duration']?.toString(),
      cost: asInt(json['cost']),
      description: '${json['description'] ?? ''}',
    );
  }
}

/// One itinerary as the backend returns it.
class ItineraryCard {
  const ItineraryCard({
    required this.itineraryId,
    required this.title,
    this.city,
    this.pricePerPerson,
    this.durationInDays,
    this.visitorsAverageRating,
    this.ratingsCount,
    this.coverPhoto,
    this.photos = const <String>[],
    this.url,
    this.costs = const <Map<String, dynamic>>[],
    this.steps = const <ItineraryStop>[],
  });
  final String itineraryId;
  final String title;
  final String? city;
  final int? pricePerPerson;
  final int? durationInDays;
  final int? visitorsAverageRating;
  final int? ratingsCount;
  final String? coverPhoto;
  final List<String> photos;
  final String? url;
  final List<Map<String, dynamic>> costs;
  final List<ItineraryStop> steps;
  int? get rating => visitorsAverageRating;
  String? get coverPhotoUrl => coverPhoto;
  int get stopCount => steps.length;
  int get totalCost => pricePerPerson ??
      steps.fold<int>(0, (sum, s) => sum + s.cost);
  factory ItineraryCard.fromJson(Map<String, dynamic> json) {
    int? asIntOrNull(Object? v) =>
        v == null ? null : (v is num ? v.round() : int.tryParse('$v'));
    return ItineraryCard(
      itineraryId: '${json['itineraryId'] ?? ''}',
      title: '${json['title'] ?? ''}',
      city: json['city']?.toString(),
      pricePerPerson: asIntOrNull(json['pricePerPerson']),
      durationInDays: asIntOrNull(json['durationInDays']),
      visitorsAverageRating: asIntOrNull(
          json['visitorsAverageRating'] ?? json['rating']),
      ratingsCount: asIntOrNull(json['ratingsCount']),
      coverPhoto: (json['coverPhoto'] ?? json['coverPhotoUrl'])?.toString(),
      photos: (json['photos'] as List<dynamic>? ?? <dynamic>[])
          .map((Object? v) => '$v').toList(growable: false),
      url: json['url']?.toString(),
      costs: (json['costs'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false),
      steps: (json['steps'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => ItineraryStop.fromJson(Map<String, dynamic>.from(e)))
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

  static const AiUsage empty = AiUsage(used: 0, limit: 30, remaining: 30);

  factory AiUsage.fromJson(Map<String, dynamic>? json) {
    if (json == null) return AiUsage.empty;
    int asInt(Object? value, int fallback) {
      if (value is num) return value.round();
      return int.tryParse('$value') ?? fallback;
    }

    final int limit = asInt(json['limit'], 30);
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
    this.isLimit = false,
    this.isError = false,
  });

  final ChatRole role;
  final String text;
  final List<OutingCard> cards;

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
    required this.usage,
  });

  final String chatId;
  final String reply;
  final List<OutingCard> cards;
  final AiUsage usage;

  factory AiChatResponse.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawCards =
        json['cards'] as List<dynamic>? ?? <dynamic>[];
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

/// HTTP 429: the user used all 30 messages for today.
class DailyLimitException extends AiApiException {
  DailyLimitException(this.usage, String message)
    : super(429, 'daily_limit_reached', message);

  final AiUsage usage;
}
