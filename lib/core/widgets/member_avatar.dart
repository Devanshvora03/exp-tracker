import 'package:flutter/material.dart';

import '../../data/models/models.dart';

class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    super.key,
    required this.profile,
    this.size = 36,
  });

  final Profile profile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = _parse(profile.avatarColor);
    return Semantics(
      label: profile.displayName,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          shape: BoxShape.circle,
        ),
        child: Text(
          profile.initials,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.34,
          ),
        ),
      ),
    );
  }

  Color _parse(String hex) {
    final value = hex.replaceAll('#', '');
    return Color(int.parse('FF$value', radix: 16));
  }
}
