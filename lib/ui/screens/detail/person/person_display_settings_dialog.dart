import 'package:flutter/material.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../preference/user_preferences.dart';

class PersonDisplaySettingsDialog extends StatefulWidget {
  final UserPreferences prefs;

  const PersonDisplaySettingsDialog({super.key, required this.prefs});

  @override
  State<PersonDisplaySettingsDialog> createState() =>
      _PersonDisplaySettingsDialogState();
}

class _PersonDisplaySettingsDialogState
    extends State<PersonDisplaySettingsDialog> {
  late String _sortOption;
  late bool _groupItems;
  DateTime? _lastTapTime;

  @override
  void initState() {
    super.initState();
    _sortOption = widget.prefs.get(UserPreferences.personPageSortOption);
    _groupItems = widget.prefs.get(UserPreferences.personPageGroupItems);
  }

  @override
  void didUpdateWidget(covariant PersonDisplaySettingsDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sortOption = widget.prefs.get(UserPreferences.personPageSortOption);
    _groupItems = widget.prefs.get(UserPreferences.personPageGroupItems);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onSurface = AppColorScheme.onSurface;
    final accent = AppColorScheme.accent;
    final dividerColor = onSurface.withValues(alpha: 0.12);
    final sectionColor = onSurface.withValues(alpha: 0.72);
    final dialogWidth = (MediaQuery.sizeOf(context).width - 32).clamp(
      280.0,
      380.0,
    );

    return Dialog(
      backgroundColor: AppColorScheme.surface.withValues(alpha: 0.92),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.circular(20),
        side: ThemeRegistry.active.borders.chipBorder.copyWith(
          color: onSurface.withValues(alpha: 0.18),
        ),
      ),
      child: SizedBox(
        width: dialogWidth,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 20),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Text(
                l10n.displayOptions,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: onSurface,
                ),
              ),
            ),
            Divider(color: dividerColor),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
              child: Text(
                l10n.sortBy,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: sectionColor,
                ),
              ),
            ),
            _radioTile(
              label: l10n.settingsAlphabetical,
              selected: _sortOption == 'alphabetical',
              onTap: () => _updateSort('alphabetical'),
              accent: accent,
              onSurface: onSurface,
            ),
            _radioTile(
              label: l10n.releaseDateAscending,
              selected: _sortOption == 'releaseDateAsc',
              onTap: () => _updateSort('releaseDateAsc'),
              accent: accent,
              onSurface: onSurface,
            ),
            _radioTile(
              label: l10n.releaseDateDescending,
              selected: _sortOption == 'releaseDateDesc',
              onTap: () => _updateSort('releaseDateDesc'),
              accent: accent,
              onSurface: onSurface,
            ),
            Divider(color: dividerColor),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
              child: Text(
                l10n.groupContributions,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: sectionColor,
                ),
              ),
            ),
            _checkboxTile(
              label: l10n.groupMultipleRoles,
              checked: _groupItems,
              onTap: () => _updateGroup(!_groupItems),
              accent: accent,
              onSurface: onSurface,
            ),
          ],
        ),
      ),
    );
  }

  bool _shouldThrottleTap() {
    final now = DateTime.now();
    if (_lastTapTime != null &&
        now.difference(_lastTapTime!) < const Duration(milliseconds: 300)) {
      return true;
    }
    _lastTapTime = now;
    return false;
  }

  void _updateSort(String option) {
    if (_shouldThrottleTap()) return;
    setState(() {
      _sortOption = option;
    });
    widget.prefs.set(UserPreferences.personPageSortOption, option);
  }

  void _updateGroup(bool value) {
    if (_shouldThrottleTap()) return;
    setState(() {
      _groupItems = value;
    });
    widget.prefs.set(UserPreferences.personPageGroupItems, value);
  }

  Widget _radioTile({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    Color? accent,
    required Color onSurface,
  }) {
    final effectiveAccent = accent ?? AppColorScheme.accent;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.fromBorderSide(
                  ThemeRegistry.active.borders.chipBorder.copyWith(
                    color: selected
                        ? effectiveAccent
                        : onSurface.withValues(alpha: 0.5),
                    width: 2,
                  ),
                ),
                color: selected ? effectiveAccent : Colors.transparent,
              ),
              child: selected
                  ? Center(
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: onSurface,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  color: selected
                      ? onSurface
                      : onSurface.withValues(alpha: 0.72),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _checkboxTile({
    required String label,
    required bool checked,
    required VoidCallback onTap,
    required Color accent,
    required Color onSurface,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                borderRadius: AppRadius.circular(4),
                border: Border.fromBorderSide(
                  ThemeRegistry.active.borders.chipBorder.copyWith(
                    color: checked ? accent : onSurface.withValues(alpha: 0.5),
                    width: 2,
                  ),
                ),
                color: checked ? accent : Colors.transparent,
              ),
              child: checked
                  ? Center(
                      child: Text(
                        '✓',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: onSurface,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  color: checked
                      ? onSurface
                      : onSurface.withValues(alpha: 0.72),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
