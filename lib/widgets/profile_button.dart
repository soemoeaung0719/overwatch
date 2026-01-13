import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/user_provider.dart';

class ProfileButton extends ConsumerWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserDocProvider);

    return userAsync.when(
      loading: () => _buildPlaceholder(),
      error: (_, __) => _buildPlaceholder(),
      data: (snapshot) {
        final data = snapshot.data();
        final photoUrl = data?['photo'] as String?;
        final name = data?['name'] as String?;

        return GestureDetector(
          onTap: () => Navigator.pushNamed(context, '/profile'),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: Colors.grey.shade300,
                backgroundImage:
                    (photoUrl?.isNotEmpty ?? false)
                        ? NetworkImage(photoUrl!)
                        : null,
                child: (photoUrl?.isEmpty ?? true)
                    ? const Icon(
                        Icons.person,
                        color: Colors.black54,
                        size: 26,
                      )
                    : null,
              ),
              if (name?.isNotEmpty ?? false) ...[
                const SizedBox(width: 8),
                Text(
                  name!,
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 16,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildPlaceholder() {
    return const CircleAvatar(
      radius: 22,
      backgroundColor: Colors.grey,
      child: Icon(Icons.person, color: Colors.black54),
    );
  }
}
