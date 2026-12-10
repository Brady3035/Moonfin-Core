part of '../item_detail_screen.dart';

class PersonHeader extends StatelessWidget {
  final AggregatedItem item;
  final ImageApi imageApi;
  final bool showBirthplace;

  const PersonHeader({
    required this.item,
    required this.imageApi,
    this.showBirthplace = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = _isCompact(context);
    final safeTop = MediaQuery.of(context).padding.top;
    String? imageUrl;
    if (item.primaryImageTag != null && !item.id.startsWith('tmdb:')) {
      imageUrl = imageApi.getPrimaryImageUrl(
        item.id,
        maxHeight: 400,
        tag: item.primaryImageTag,
      );
    } else {
      final profilePath = item.rawData['ProfilePath'] as String?;
      if (profilePath != null && profilePath.isNotEmpty) {
        imageUrl = 'https://image.tmdb.org/t/p/w500$profilePath';
      }
    }

    final avatarRadius = isMobile ? 60.0 : 80.0;
    final avatar = CircleAvatar(
      radius: avatarRadius,
      backgroundColor: Colors.white.withValues(alpha: 0.1),
      backgroundImage: imageUrl != null
          ? offlineAwareImageProvider(imageUrl)
          : null,
      child: imageUrl == null
          ? AdaptiveIcon(
              Icons.person,
              color: Colors.white54,
              size: isMobile ? 48 : 64,
            )
          : null,
    );

    final info = Column(
      crossAxisAlignment: isMobile
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        if (!isMobile) const SizedBox(height: 16),
        Text(
          item.name,
          style:
              (isMobile
                      ? theme.textTheme.headlineSmall
                      : theme.textTheme.headlineLarge)
                  ?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    shadows: _textShadows,
                  ),
          textAlign: isMobile ? TextAlign.center : TextAlign.start,
        ),
        const SizedBox(height: 8),
        PersonDates(item: item),
        if (showBirthplace && item.productionLocations.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              item.productionLocations.first,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white.withValues(alpha: 0.7),
                shadows: _textShadows,
              ),
            ),
          ),
      ],
    );

    return Padding(
      padding: EdgeInsets.only(top: safeTop + (isMobile ? 60 : 80)),
      child: isMobile
          ? Column(children: [avatar, const SizedBox(height: 16), info])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                avatar,
                const SizedBox(width: 32),
                Expanded(child: info),
              ],
            ),
    );
  }
}

class PersonDates extends StatelessWidget {
  final AggregatedItem item;

  const PersonDates({required this.item});

  @override
  Widget build(BuildContext context) {
    final birth = item.premiereDate;
    final death = item.endDate;
    if (birth == null && death == null) return const SizedBox.shrink();

    final parts = <String>[];
    if (birth != null) {
      parts.add(AppLocalizations.of(context).born(_formatDate(birth)));
    }
    if (death != null) {
      parts.add(AppLocalizations.of(context).died(_formatDate(death)));
    } else if (birth != null) {
      final age = _calculateAge(birth);
      if (age > 0) parts.add(AppLocalizations.of(context).age(age));
    }

    return Text(
      parts.join('  \u2022  '),
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Colors.white.withValues(alpha: 0.7),
        shadows: _textShadows,
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  int _calculateAge(DateTime birth) {
    final now = DateTime.now();
    var age = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      age--;
    }
    return age;
  }
}

class PersonDatesVertical extends StatelessWidget {
  final AggregatedItem item;

  const PersonDatesVertical({required this.item});

  @override
  Widget build(BuildContext context) {
    final birth = item.premiereDate;
    final death = item.endDate;
    if (birth == null && death == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Colors.white.withValues(alpha: 0.7),
      shadows: _textShadows,
    );

    final lines = <String>[];
    if (birth != null) {
      lines.add(l10n.born(_formatDate(birth)));
    }
    if (death != null) {
      lines.add(l10n.died(_formatDate(death)));
    } else if (birth != null) {
      final age = _calculateAge(birth);
      if (age > 0) lines.add(l10n.age(age));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: lines
          .map(
            (line) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(line, style: style, textAlign: TextAlign.center),
            ),
          )
          .toList(),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  int _calculateAge(DateTime birth) {
    final now = DateTime.now();
    var age = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      age--;
    }
    return age;
  }
}
