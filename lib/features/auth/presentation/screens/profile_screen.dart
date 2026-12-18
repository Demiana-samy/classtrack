import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/animations/fade_slide_in.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/auth/domain/entities/app_user.dart';
import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';

/// #17 Profile: who is signed in (name, role, student ID) + Log out.
/// Report screenshots are taken with this screen so the name / ID is visible.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthViewModel vm) => vm.state.user);
    return Scaffold(
      appBar: AppBar(title: const Text('My profile')),
      body: user == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                FadeSlideIn(child: _Header(user: user)),
                const SizedBox(height: 24),
                FadeSlideIn(
                  index: 1,
                  child:
                      _InfoTile(icon: Icons.person_outline, label: 'Full name', value: user.name),
                ),
                FadeSlideIn(
                  index: 2,
                  child: _InfoTile(icon: Icons.alternate_email, label: 'Email', value: user.email),
                ),
                if (!user.isTeacher)
                  FadeSlideIn(
                    index: 3,
                    child: _InfoTile(
                      icon: Icons.badge_outlined,
                      label: 'Student ID',
                      value: (user.studentId ?? '').isEmpty ? '-' : user.studentId!,
                    ),
                  ),
                const SizedBox(height: 24),
                FadeSlideIn(
                  index: 4,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => context.read<AuthViewModel>().logout(),
                    icon: const Icon(Icons.logout),
                    label: const Text('Log out'),
                  ),
                ),
              ],
            ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.user});

  final AppUser user;

  String get _initials {
    final parts = user.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final roleColor = user.isTeacher ? AppColors.warning : AppColors.success;
    return Column(
      children: [
        CircleAvatar(
          radius: 44,
          backgroundColor: AppColors.primaryDark,
          child: Text(
            _initials,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600, color: Colors.white),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          user.name,
          key: const Key('profile-name'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: roleColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            user.isTeacher ? 'Teacher' : 'Student',
            style: TextStyle(color: roleColor, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(icon, color: AppColors.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
