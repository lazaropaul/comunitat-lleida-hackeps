import 'package:flutter/material.dart';

import '../models/monthly_wrap.dart';

class DailyChallengeCard extends StatelessWidget {
  const DailyChallengeCard({super.key, required this.challenge});

  final DailyChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = challenge.completed;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: done ? theme.colorScheme.secondaryContainer : null,
      child: ListTile(
        leading: Icon(done ? Icons.check_circle : Icons.flag_outlined),
        title: Text(done ? 'Repte del dia completat' : challenge.title),
        subtitle: Text(done
            ? '+${challenge.rewardPoints} punts sumats'
            : '${challenge.progress}/${challenge.goal} · +${challenge.rewardPoints} punts'),
        trailing: SizedBox(
          width: 36,
          height: 36,
          child: CircularProgressIndicator(
            value: challenge.progress / challenge.goal,
            strokeWidth: 4,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ),
      ),
    );
  }
}
