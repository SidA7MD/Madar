import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import 'prayer_repository.dart';
import 'prayers_controller.dart';
import 'times_screen.dart' show pickTime;

Future<void> showAddTimeSheet(BuildContext context) {
  // A snackbar left over from an earlier action would cover the sheet's button.
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const AddTimeSheet(),
  );
}

class AddTimeSheet extends ConsumerStatefulWidget {
  const AddTimeSheet({super.key});

  @override
  ConsumerState<AddTimeSheet> createState() => _AddTimeSheetState();
}

class _AddTimeSheetState extends ConsumerState<AddTimeSheet> {
  final _name = TextEditingController();
  int _minutes = 21 * 60;
  AddTimeError? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final controller = ref.read(prayersProvider.notifier);
    final error = controller.validate(name: _name.text, minutes: _minutes);
    if (error != null) {
      setState(() => _error = error);
      unawaited(HapticFeedback.heavyImpact());
      return;
    }
    setState(() => _saving = true);
    try {
      unawaited(HapticFeedback.lightImpact());
      await controller.addCustom(name: _name.text, minutes: _minutes);
      // The new row appearing in the sorted list is the confirmation.
      if (mounted) Navigator.of(context).pop();
    } on AddTimeException catch (e) {
      setState(() {
        _error = e.error;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: Space.xl,
          end: Space.xl,
          bottom: MediaQuery.viewInsetsOf(context).bottom + Space.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('وقت خاص', style: AppText.title()),
            ),
            const SizedBox(height: Space.xs),
            Text(
              'مثل قيام الليل أو الضحى. يظهر في الرئيسية مع تنبيهه.',
              style: AppText.caption(),
            ),
            const SizedBox(height: Space.xl),
            TextField(
              controller: _name,
              autofocus: true,
              textInputAction: TextInputAction.done,
              maxLength: 24,
              style: AppText.body(),
              decoration: InputDecoration(
                labelText: 'الاسم',
                hintText: 'قيام الليل',
                errorText: error == AddTimeError.emptyName
                    ? const AddTimeException(AddTimeError.emptyName).message
                    : null,
              ),
              onChanged: (_) {
                if (_error == AddTimeError.emptyName) {
                  setState(() => _error = null);
                }
              },
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: Space.sm),
            Material(
              color: AppColors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Radii.chip),
                side: BorderSide(
                  color: error == AddTimeError.duplicateTime
                      ? AppColors.danger
                      : AppColors.borderLight,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(Radii.chip),
                onTap: () async {
                  final picked = await pickTime(context, _minutes);
                  if (picked != null) {
                    setState(() {
                      _minutes = picked;
                      if (_error == AddTimeError.duplicateTime) _error = null;
                    });
                  }
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: Space.lg,
                    vertical: Space.md,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: AppColors.mutedLight,
                      ),
                      const SizedBox(width: Space.md),
                      Expanded(child: Text('الوقت', style: AppText.body())),
                      TimeText(_minutes, style: AppText.time(size: 20)),
                    ],
                  ),
                ),
              ),
            ),
            if (error != null && error != AddTimeError.emptyName)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  top: Space.sm,
                  start: Space.md,
                ),
                child: Text(
                  AddTimeException(error).message,
                  style: readex(12, FontWeight.w500, color: AppColors.danger),
                ),
              ),
            const SizedBox(height: Space.xl),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
  }
}
