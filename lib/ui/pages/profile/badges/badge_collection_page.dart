import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../api/badge_api.dart';
import '../../../../config/icon_font.dart';
import '../../../../model/achievement_badge.dart';

const _badgeBackground = Color(0xFF20232C);
const _badgeSurface = Color(0xFF2D313B);
const _badgeSecondary = Color(0xFFC4C8D2);
const _badgeGold = Color(0xFFE9BA66);
const _badgeOutline = Color(0xFF49505C);

class BadgeCollectionPage extends StatefulWidget {
  const BadgeCollectionPage({super.key, this.load});

  final Future<BadgeSnapshot> Function()? load;

  @override
  State<BadgeCollectionPage> createState() => _BadgeCollectionPageState();
}

class _BadgeCollectionPageState extends State<BadgeCollectionPage> {
  BadgeSnapshot? _snapshot;
  bool _loading = true;
  bool _failed = false;
  bool _earnedOnly = false;
  int _request = 0;
  bool get _chinese => Get.locale?.languageCode == 'zh';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _failed = false;
      _snapshot = null;
    });
    try {
      final snapshot = await (widget.load ?? BadgeApi.collection)();
      if (mounted && request == _request) setState(() => _snapshot = snapshot);
    } catch (_) {
      if (mounted && request == _request) setState(() => _failed = true);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final ready = !_loading && !_failed && snapshot?.available == true;
    final count = snapshot?.earnedCount ?? 0;
    final catalogue = snapshot?.badges ?? const <AchievementBadge>[];
    final earnedIds =
        snapshot?.awards.map((a) => a.badgeId).toSet() ?? <String>{};
    final badges = [
      ...catalogue.where((badge) => earnedIds.contains(badge.id)),
      if (!_earnedOnly)
        ...catalogue.where((badge) => !earnedIds.contains(badge.id)),
    ];
    return Scaffold(
      backgroundColor: _badgeBackground,
      appBar: AppBar(
        backgroundColor: const Color(0xFF242732),
        scrolledUnderElevation: 0,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Badges'.tr,
          style: const TextStyle(
            fontFamily: FONT_MEDIUM,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: _badgeGold,
          backgroundColor: _badgeSurface,
          onRefresh: _load,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = (constraints.maxWidth - 56) / 3;
              final artSize = math.min(tileWidth, 112.0);
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              return CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    sliver: SliverToBoxAdapter(
                      child: _header(ready, count, catalogue.length),
                    ),
                  ),
                  if (_loading)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: _badgeSecondary,
                        ),
                      ),
                    )
                  else if (!ready)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _notice(
                        _failed
                            ? 'Badges could not be loaded.'
                            : 'Badge records are not available yet.',
                        retry: true,
                      ),
                    )
                  else if (catalogue.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _notice(
                        'No badges are available yet.',
                        retry: true,
                      ),
                    )
                  else if (badges.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _notice(
                        'Your collection starts here.',
                        retry: false,
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 14,
                          mainAxisExtent: artSize + 24 + 64 * textScale,
                        ),
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final badge = badges[index];
                          final awards = snapshot!.awardsFor(badge.id);
                          final name = snapshot
                              .nameFor(badge, chinese: _chinese)
                              .tr;
                          final status = awards.isEmpty
                              ? 'Locked'.tr
                              : _awardLabel(
                                  context,
                                  awards.first,
                                  compact: true,
                                );
                          return Semantics(
                            button: true,
                            label: '$name. $status',
                            hint: 'View badge details'.tr,
                            child: InkWell(
                              key: ValueKey('badge-${badge.id}'),
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => _showDetail(badge, snapshot),
                              child: ExcludeSemantics(
                                child: Column(
                                  children: [
                                    _BadgeArt(
                                      badge: badge,
                                      locked: awards.isEmpty,
                                      size: artSize,
                                      count: awards.length,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      name,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: FONT_MEDIUM,
                                        color: Colors.white,
                                        fontSize: 14,
                                        height: 1.2,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text.rich(
                                      TextSpan(
                                        children: [
                                          if (awards.isEmpty)
                                            const WidgetSpan(
                                              alignment:
                                                  PlaceholderAlignment.middle,
                                              child: Padding(
                                                padding: EdgeInsets.only(
                                                  right: 3,
                                                ),
                                                child: Icon(
                                                  Icons.lock_outline,
                                                  size: 12,
                                                  color: _badgeSecondary,
                                                ),
                                              ),
                                            ),
                                          TextSpan(text: status),
                                        ],
                                      ),
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: FONT_MEDIUM,
                                        color: _badgeSecondary,
                                        fontSize: 12,
                                        height: 1.25,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }, childCount: badges.length),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(bool ready, int count, int total) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF463828), Color(0xFF2A2D35)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: _badgeGold.withValues(alpha: .3)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your collection'.tr,
              style: const TextStyle(
                fontFamily: FONT_MEDIUM,
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (ready) ...[
              const SizedBox(height: 6),
              Text(
                'badge_count'.trParams({'earned': '$count', 'total': '$total'}),
                style: const TextStyle(
                  fontFamily: FONT_MEDIUM,
                  color: _badgeGold,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Tap a badge to see how to earn it.'.tr,
              style: const TextStyle(
                fontFamily: FONT_MEDIUM,
                color: _badgeSecondary,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
      if (ready) ...[
        const SizedBox(height: 12),
        Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: _badgeOutline)),
          ),
          child: Row(
            children: [
              _tab('${'All'.tr} $total', false),
              const SizedBox(width: 16),
              _tab('${'Earned'.tr} $count', true),
            ],
          ),
        ),
      ],
    ],
  );

  Widget _tab(String label, bool earned) => Semantics(
    selected: _earnedOnly == earned,
    child: Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            width: 2,
            color: _earnedOnly == earned ? _badgeGold : Colors.transparent,
          ),
        ),
      ),
      child: TextButton(
        onPressed: () => setState(() => _earnedOnly = earned),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: _earnedOnly == earned
              ? Colors.white
              : _badgeSecondary,
          textStyle: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            fontFamily: FONT_MEDIUM,
          ),
        ),
        child: Text(label),
      ),
    ),
  );

  Widget _notice(String message, {required bool retry}) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          message.tr,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: FONT_MEDIUM,
            color: _badgeSecondary,
            fontSize: 16,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: retry ? _load : () => setState(() => _earnedOnly = false),
          style: TextButton.styleFrom(foregroundColor: _badgeGold),
          child: Text((retry ? 'Try again' : 'Show all badges').tr),
        ),
      ],
    ),
  );

  void _showDetail(AchievementBadge badge, BadgeSnapshot snapshot) {
    final awards = snapshot.awardsFor(badge.id);
    final description = snapshot.descriptionFor(badge, chinese: _chinese);
    final countingStart = snapshot.countingStartFor(badge);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _badgeSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ),
                Center(
                  child: _BadgeArt(
                    badge: badge,
                    locked: awards.isEmpty,
                    size: 128,
                    count: awards.length,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  snapshot.nameFor(badge, chinese: _chinese).tr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: FONT_MEDIUM,
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  (awards.isEmpty ? 'Not earned yet' : 'Earned').tr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: FONT_MEDIUM,
                    color: _badgeSecondary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'How to unlock'.tr,
                  style: const TextStyle(
                    fontFamily: FONT_MEDIUM,
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  description.isNotEmpty
                      ? description.tr
                      : badge.monthly
                      ? 'badge_monthly_rule'.trParams({
                          'game': snapshot.nameFor(badge, chinese: _chinese),
                        })
                      : 'Badge requirements are not available yet.'.tr,
                  style: const TextStyle(
                    fontFamily: FONT_MEDIUM,
                    color: Colors.white,
                    fontSize: 15,
                    height: 1.6,
                  ),
                ),
                if (countingStart != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'badge_counting_start'.trParams({
                      'date': MaterialLocalizations.of(
                        context,
                      ).formatShortDate(countingStart),
                    }),
                    style: const TextStyle(
                      fontFamily: FONT_MEDIUM,
                      color: _badgeSecondary,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
                if (awards.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Award history'.tr,
                    style: const TextStyle(
                      fontFamily: FONT_MEDIUM,
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  for (final award in awards)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _awardLabel(context, award) +
                            (award.rank == null
                                ? ''
                                : ' · ${'badge_rank'.trParams({'rank': '${award.rank}'})}'),
                        style: const TextStyle(
                          fontFamily: FONT_MEDIUM,
                          color: _badgeSecondary,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: _badgeGold,
                    foregroundColor: _badgeBackground,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text('Got it'.tr),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _awardLabel(
  BuildContext context,
  BadgeAward award, {
  bool compact = false,
}) {
  final localizations = MaterialLocalizations.of(context);
  if (award.month != null) {
    final date = DateTime.parse('${award.month}-01');
    return localizations.formatMonthYear(date);
  }
  // Calendar award dates must not move to another day in the device's timezone.
  final date = DateTime.parse(award.awardedAt!.substring(0, 10));
  return compact
      ? localizations.formatShortMonthDay(date)
      : localizations.formatShortDate(date);
}

class _BadgeArt extends StatelessWidget {
  const _BadgeArt({
    required this.badge,
    required this.locked,
    required this.size,
    this.count = 0,
  });
  final AchievementBadge badge;
  final bool locked;
  final double size;
  final int count;

  @override
  Widget build(BuildContext context) {
    final surface = locked ? _badgeSurface : const Color(0xFF3A3229);
    final fallback = badge.asset == null
        ? Icon(
            Icons.workspace_premium_outlined,
            size: size * .55,
            color: _badgeGold,
          )
        : Image.asset(
            badge.asset!,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          );
    final image = badge.imageUrl == null
        ? fallback
        : Image.network(
            badge.imageUrl!,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stack) => fallback,
            loadingBuilder: (context, child, progress) =>
                progress == null ? child : fallback,
          );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: locked ? _badgeOutline : _badgeGold,
          width: locked ? 1 : 1.3,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.all(6),
            child: ClipRect(
              child: ColorFiltered(
                // Blend the original dark artwork grounds into their display surface.
                colorFilter: ColorFilter.mode(surface, BlendMode.lighten),
                child: locked
                    ? ColorFiltered(
                        colorFilter: const ColorFilter.matrix([
                          .44882,
                          .50064,
                          .05054,
                          0,
                          0,
                          .14882,
                          .80064,
                          .05054,
                          0,
                          0,
                          .14882,
                          .50064,
                          .35054,
                          0,
                          0,
                          0,
                          0,
                          0,
                          1,
                          0,
                        ]),
                        child: image,
                      )
                    : image,
              ),
            ),
          ),
          if (count > 1)
            Positioned(
              right: 3,
              bottom: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: _badgeGold,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '×$count',
                  style: const TextStyle(
                    fontFamily: FONT_MEDIUM,
                    color: _badgeBackground,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
