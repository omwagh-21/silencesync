import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/spacing.dart';
import 'common_controls.dart';

class ProfileAvatarOption {
  final String assetPath;
  final String label;

  const ProfileAvatarOption({
    required this.assetPath,
    required this.label,
  });
}

/// Curated set of 4 built-in profile pictures for QuiteTime users.
class ProfileAvatars {
  ProfileAvatars._();

  /// Default avatar shown when the user has not chosen a custom avatar yet.
  static const String defaultAvatarAsset = 'assets/images/avatar_4.jpg';

  static const List<ProfileAvatarOption> options = [
    ProfileAvatarOption(
      assetPath: 'assets/images/avatar_1.jpg',
      label: 'Focus',
    ),
    ProfileAvatarOption(
      assetPath: 'assets/images/avatar_2.jpg',
      label: 'Calm',
    ),
    ProfileAvatarOption(
      assetPath: 'assets/images/avatar_3.jpg',
      label: 'Quiet Owl',
    ),
    ProfileAvatarOption(
      assetPath: 'assets/images/avatar_4.jpg',
      label: 'Night Sky',
    ),
  ];
}

/// Displays the selected bundled profile picture, falling back to user initials.
class ProfileAvatar extends StatelessWidget {
  final String? avatarAsset;
  final String initials;
  final double size;
  final double borderRadius;
  final Color? backgroundColor;

  const ProfileAvatar({
    super.key,
    this.avatarAsset,
    required this.initials,
    this.size = 40,
    this.borderRadius = 20,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.primary(context);
    final hasAsset = avatarAsset != null && avatarAsset!.isNotEmpty;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodePx = (size * dpr).round().clamp(32, 512);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: hasAsset
          ? Image.asset(
              avatarAsset!,
              width: size,
              height: size,
              cacheWidth: decodePx,
              cacheHeight: decodePx,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _initialsText(),
            )
          : _initialsText(),
    );
  }

  Widget _initialsText() {
    return Text(
      initials,
      style: TextStyle(
        fontFamily: AppTypography.fontFamily,
        color: Colors.white,
        fontSize: size * 0.36,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

/// Bottom sheet allowing the user to pick one of 4 profile pictures (or revert to initials).
class ProfileAvatarPickerSheet extends StatelessWidget {
  final String? selectedAsset;
  final ValueChanged<String?> onSelect;

  const ProfileAvatarPickerSheet({
    super.key,
    required this.selectedAsset,
    required this.onSelect,
  });

  static Future<void> show(
    BuildContext context, {
    required String? selectedAsset,
    required ValueChanged<String?> onSelect,
  }) {
    return CommonBottomSheet.show<void>(
      context,
      builder: (_) => ProfileAvatarPickerSheet(
        selectedAsset: selectedAsset,
        onSelect: onSelect,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CommonBottomSheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose Profile Picture',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Pick one of 4 avatars for your profile.',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 12.5,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _AvatarOptionTile(
                          index: 0,
                          selectedAsset: selectedAsset,
                          onSelect: onSelect,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _AvatarOptionTile(
                          index: 1,
                          selectedAsset: selectedAsset,
                          onSelect: onSelect,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _AvatarOptionTile(
                          index: 2,
                          selectedAsset: selectedAsset,
                          onSelect: onSelect,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _AvatarOptionTile(
                          index: 3,
                          selectedAsset: selectedAsset,
                          onSelect: onSelect,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (selectedAsset != null && selectedAsset!.isNotEmpty) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () {
                onSelect(null);
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.person_outline_rounded, size: 17),
              label: const Text('Use initials instead'),
            ),
          ] else ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () {
                onSelect(ProfileAvatars.defaultAvatarAsset);
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.restore_rounded, size: 17),
              label: const Text('Use default avatar'),
            ),
          ],
        ],
      ),
    );
  }
}

class _AvatarOptionTile extends StatelessWidget {
  final int index;
  final String? selectedAsset;
  final ValueChanged<String?> onSelect;

  const _AvatarOptionTile({
    required this.index,
    required this.selectedAsset,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primary(context);
    final option = ProfileAvatars.options[index];
    final isSelected = selectedAsset == option.assetPath;
    final isDefault = option.assetPath == ProfileAvatars.defaultAvatarAsset;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('avatar_option_${index + 1}'),
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        onTap: () {
          HapticFeedback.selectionClick();
          onSelect(option.assetPath);
          Navigator.of(context).pop();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          decoration: BoxDecoration(
            color: isSelected
                ? primary.withValues(alpha: 0.10)
                : AppColors.secondaryBackground(context),
            borderRadius: BorderRadius.circular(Spacing.radiusLg),
            border: Border.all(
              color: isSelected ? primary : AppColors.divider(context),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  ProfileAvatar(
                    avatarAsset: option.assetPath,
                    initials: option.label[0],
                    size: 80,
                    borderRadius: 40,
                  ),
                  if (isDefault)
                    Positioned(
                      left: -6,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.card(context),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: primary.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          'Default',
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ),
                    ),
                  if (isSelected)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.card(context),
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                option.label,
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? primary : AppColors.textPrimary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
