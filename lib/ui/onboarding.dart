import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'settings.dart' show showRestoreSheet;
import 'widgets.dart';

/// One screen: currency and the daily reminder. Everything else has a sensible default.
class Onboarding extends StatefulWidget {
  const Onboarding({super.key});

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  String _currency = 'PKR';
  bool _remind = true;
  TimeOfDay _time = const TimeOfDay(hour: 22, minute: 0);
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    final app = AppScope.read(context);
    // Permission is requested here, at the moment the user opts in.
    final remind = _remind && await app.reminders.requestPermission();
    await app.updateSettings(
      app.settings.copyWith(
        onboarded: true,
        currencyCode: _currency,
        reminderEnabled: remind,
        reminderHour: _time.hour,
        reminderMinute: _time.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Atmosphere(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(gutter + 4, 40, gutter + 4, 24),
            children: [
              Image.asset('assets/logo.png', width: 52, height: 52, alignment: Alignment.centerLeft, semanticLabel: 'LifeSync logo'),
              const SizedBox(height: 28),
              Text('A calm record of\nwhere your money goes.', style: context.text.headlineMedium),
              const SizedBox(height: 12),
              Text('Two quick choices and you can record your first expense.', style: context.text.bodyLarge!.copyWith(color: p.textMuted)),
              const SizedBox(height: 36),
              Text('Currency', style: context.text.titleSmall),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in currencies)
                    Pill(label: '${c.code}  ${c.symbol}', selected: c.code == _currency, onTap: () => setState(() => _currency = c.code)),
                ],
              ),
              const SizedBox(height: 32),
              Glass(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    SwitchListTile(
                      value: _remind,
                      onChanged: (v) => setState(() => _remind = v),
                      title: Text('Daily reminder', style: context.text.bodyLarge),
                      subtitle: Text("A nudge to record the day's expenses", style: context.text.bodySmall),
                    ),
                    if (_remind) ...[
                      const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Divider()),
                      ListTile(
                        title: Text('Remind me at', style: context.text.bodyLarge),
                        trailing: Text(_time.format(context), style: context.text.titleMedium!.copyWith(color: p.accentText)),
                        onTap: () async {
                          final t = await showTimePicker(context: context, initialTime: _time);
                          if (t != null) setState(() => _time = t);
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text('You can change these any time in Settings.', style: context.text.labelSmall),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: () => showRestoreSheet(context), child: const Text('Have a backup? Restore it')),
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 12),
            child: FilledButton(onPressed: _busy ? null : _start, child: const Text('Start')),
          ),
        ),
      ),
    );
  }
}
