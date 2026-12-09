class AchievementBadge {
  const AchievementBadge(
    this.id,
    this.name,
    this.description, {
    this.monthly = false,
    this.artworkKey,
    this.imageUrl,
  });

  final String id;
  final String name;
  final String description;
  final bool monthly;
  final String? artworkKey;
  final String? imageUrl;
  String? get asset {
    final key = achievementBadges.any((badge) => badge.id == artworkKey)
        ? artworkKey
        : achievementBadges.any((badge) => badge.id == id)
        ? id
        : null;
    return key == null ? null : 'assets/images/honours/$key.png';
  }
}

const achievementBadges = <AchievementBadge>[
  AchievementBadge(
    'first-quest',
    'First Quest',
    'Complete your first valid, settled play session of at least 30 minutes.',
  ),
  AchievementBadge(
    'regular',
    'Regular',
    'Complete a valid play session of at least 30 minutes on 7 different days. The days do not need to be consecutive.',
  ),
  AchievementBadge(
    'night-owl',
    'Night Owl',
    'Play for at least 60 minutes between 22:00 and 02:00 on 3 different nights, using the venue’s local time.',
  ),
  AchievementBadge(
    'weekend-player',
    'Weekend Player',
    'Complete a valid play session of at least 30 minutes on 4 different weekends.',
  ),
  AchievementBadge(
    'monthly-regular',
    'Monthly Regular',
    'Complete at least one valid 30-minute play session in each of 3 consecutive calendar months.',
  ),
  AchievementBadge(
    'veteran',
    'Veteran',
    'Reach 100 hours of total valid playtime.',
  ),
  AchievementBadge(
    '100-days-together',
    '100 Days Together',
    'Complete a valid play session of at least 30 minutes on 100 different days. The days do not need to be consecutive.',
  ),
  AchievementBadge(
    'gear-up',
    'Gear Up',
    'Complete your first fulfilled and settled equipment rental order.',
  ),
  AchievementBadge(
    'legend',
    'Legend',
    'Earn First Quest, Regular, Night Owl, Weekend Player, Monthly Regular, Veteran and 100 Days Together. Gear Up and game monthly honours are separate achievements.',
  ),
  AchievementBadge('valorant', 'VALORANT', '', monthly: true),
  AchievementBadge('counter-strike-2', 'Counter-Strike 2', '', monthly: true),
  AchievementBadge('league-of-legends', 'League of Legends', '', monthly: true),
  AchievementBadge('fortnite', 'Fortnite', '', monthly: true),
  AchievementBadge('roblox', 'Roblox', '', monthly: true),
  AchievementBadge('pubg', 'PUBG: BATTLEGROUNDS', '', monthly: true),
  AchievementBadge('overwatch-2', 'Overwatch 2', '', monthly: true),
  AchievementBadge('dota-2', 'Dota 2', '', monthly: true),
];

class BadgeAward {
  const BadgeAward(this.badgeId, {this.awardedAt, this.month, this.rank});

  final String badgeId;
  final String? awardedAt;
  final String? month;
  final int? rank;
  String get sortKey => month ?? awardedAt ?? '';
}

class BadgeSnapshot {
  const BadgeSnapshot({
    this.available = true,
    this.awards = const [],
    this.definitions = const {},
    this.badges = achievementBadges,
  });

  final bool available;
  final List<BadgeAward> awards;
  final Map<String, Map> definitions;
  final List<AchievementBadge> badges;

  int get earnedCount => awards.map((a) => a.badgeId).toSet().length;
  List<BadgeAward> awardsFor(String id) =>
      awards.where((a) => a.badgeId == id).toList();

  String nameFor(AchievementBadge badge, {bool chinese = false}) =>
      (chinese ? _copy(definitions[badge.id]?['nameZh'], 100) : null) ??
      _copy(definitions[badge.id]?['nameEn'], 100) ??
      badge.name;
  String descriptionFor(AchievementBadge badge, {bool chinese = false}) =>
      (chinese ? _copy(definitions[badge.id]?['descriptionZh'], 4000) : null) ??
      _copy(definitions[badge.id]?['descriptionEn'], 4000) ??
      badge.description;

  DateTime? countingStartFor(AchievementBadge badge) {
    final value = definitions[badge.id]?['countingStartDate'];
    if (_validDate(value)) return DateTime.parse(value.substring(0, 10));
    final legacy = achievementBadges.any(
      (b) =>
          b.id == badge.id &&
          !b.monthly &&
          b.id != 'first-quest' &&
          b.id != 'legend',
    );
    return legacy ? DateTime(2026, 11, 1) : null;
  }

  static String? _copy(dynamic value, int limit) =>
      value is String && value.trim().isNotEmpty && value.length <= limit
      ? value
      : null;

  factory BadgeSnapshot.fromJson(dynamic json, {String? baseUrl}) {
    if (json is! Map) throw const FormatException('Invalid badge snapshot');
    if (json['available'] == false)
      return const BadgeSnapshot(available: false);
    // Partial award lists would incorrectly mark earned badges as locked.
    if (json['complete'] != true || json['awards'] is! List) {
      throw const FormatException('Incomplete badge snapshot');
    }
    final legacy = {for (final badge in achievementBadges) badge.id: badge};
    final definitions = <String, Map>{};
    var badges = achievementBadges;
    if (json.containsKey('definitions')) {
      if (json['definitions'] is! List) {
        throw const FormatException('Invalid badge definitions');
      }
      final catalogue = <String, AchievementBadge>{};
      for (final row in json['definitions']) {
        if (row is! Map ||
            row['code'] is! String ||
            !RegExp(
              r'^[a-zA-Z0-9][a-zA-Z0-9_-]{0,63}$',
            ).hasMatch(row['code'])) {
          throw const FormatException('Invalid badge identity');
        }
        final id = row['code'] as String;
        final fallback = legacy[id];
        final name =
            _copy(row['nameEn'], 100) ??
            _copy(row['nameZh'], 100) ??
            fallback?.name;
        if (name == null) throw const FormatException('Missing badge name');
        final art = _copy(row['artworkKey'], 128);
        catalogue[id] = AchievementBadge(
          id,
          name,
          _copy(row['descriptionEn'], 4000) ?? fallback?.description ?? '',
          monthly: row['kind'] is String
              ? row['kind'] == 'MONTHLY_GAME'
              : fallback?.monthly ?? false,
          artworkKey: art,
          imageUrl: _imageUrl(row['imageUrl'] ?? art, baseUrl),
        );
        definitions[id] = row;
      }
      badges = catalogue.values.toList();
    }
    final known = {for (final badge in badges) badge.id: badge};
    final unique = <String, BadgeAward>{};
    for (final row in json['awards']) {
      if (row is! Map) continue;
      final badge = known[row['badgeId']];
      if (badge == null) continue;
      final date = _validDate(row['awardedAt'])
          ? row['awardedAt'] as String
          : null;
      final month = row['month'];
      final rank = row['rank'];
      final monthly = badge.monthly || month != null;
      if (monthly) {
        if (month is! String ||
            !RegExp(r'^[0-9]{4}-(0[1-9]|1[0-2])$').hasMatch(month) ||
            month.startsWith('0000') ||
            rank is! int ||
            rank < 1 ||
            rank > 3)
          continue;
      } else if (date == null) {
        continue;
      }
      final award = BadgeAward(
        badge.id,
        awardedAt: date,
        month: monthly ? month : null,
        rank: monthly ? rank : null,
      );
      final key = monthly ? '${badge.id}:$month' : badge.id;
      final previous = unique[key];
      if (previous == null ||
          (monthly && previous.rank != null && rank < previous.rank!) ||
          (award.rank == previous.rank &&
              (date ?? '').compareTo(previous.awardedAt ?? '') > 0)) {
        unique[key] = award;
      }
    }
    final awards = unique.values.toList()
      ..sort((a, b) => b.sortKey.compareTo(a.sortKey));
    return BadgeSnapshot(
      awards: awards,
      definitions: definitions,
      badges: badges,
    );
  }

  static String? _imageUrl(dynamic value, String? baseUrl) {
    final raw = _copy(value, 2048);
    if (raw == null) return null;
    var uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.userInfo.isNotEmpty ||
        uri.fragment.isNotEmpty ||
        uri.pathSegments.contains('..'))
      return null;
    if (!RegExp(
      r'\.(png|jpe?g|webp|gif)$',
      caseSensitive: false,
    ).hasMatch(uri.path))
      return null;
    if (!uri.hasScheme) {
      if (!raw.startsWith('/profile/') ||
          !uri.path.startsWith('/profile/') ||
          baseUrl == null)
        return null;
      final base = Uri.tryParse(baseUrl);
      if (base == null) return null;
      uri = base.resolveUri(uri);
    } else if (uri.scheme != 'https') {
      return null;
    }
    return (uri.scheme == 'https' || uri.scheme == 'http') &&
            uri.host.isNotEmpty
        ? uri.toString()
        : null;
  }

  static bool _validDate(dynamic value) {
    if (value is! String ||
        !RegExp(
          r'^[0-9]{4}-[0-9]{2}-[0-9]{2}(T([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9](\.[0-9]+)?(Z|[+-]([01][0-9]|2[0-3]):[0-5][0-9]))?$',
        ).hasMatch(value))
      return false;
    final day = value.substring(0, 10);
    final parsedDay = DateTime.tryParse('${day}T00:00:00Z');
    return DateTime.tryParse(value) != null &&
        parsedDay != null &&
        parsedDay.toIso8601String().startsWith(day);
  }
}
