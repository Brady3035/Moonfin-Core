part of '../item_detail_screen.dart';

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        color: AppColorScheme.accentTitles
            ? AppColorScheme.accent
            : AppColorScheme.onBackground,
        fontWeight: FontWeight.bold,
        shadows: _textShadows,
        fontSize: _isCompact(context) ? 17 : null,
      ),
    );
  }
}
