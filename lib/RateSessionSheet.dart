import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';
import 'package:fyp1/Expressive.dart';
import 'package:fyp1/ReviewService.dart';
import 'package:fyp1/SessionService.dart';

/// Read-only row of stars, e.g. for a review or a rating summary.
class StarRow extends StatelessWidget {
  final double value; // 0–5, halves shown as half stars
  final double size;

  const StarRow({super.key, required this.value, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final icon = value >= i + 1
            ? Icons.star_rounded
            : value >= i + 0.5
            ? Icons.star_half_rounded
            : Icons.star_border_rounded;
        return Icon(icon, size: size, color: Colors.amber);
      }),
    );
  }
}

/// Opens the rating sheet for [session]. Returns true if a rating was saved.
Future<bool> showRateSessionSheet(BuildContext context, Session session) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _RateSessionSheet(session: session),
  );
  return saved == true;
}

class _RateSessionSheet extends StatefulWidget {
  final Session session;
  const _RateSessionSheet({required this.session});

  @override
  State<_RateSessionSheet> createState() => _RateSessionSheetState();
}

class _RateSessionSheetState extends State<_RateSessionSheet> {
  static const _labels = ['', 'Poor', 'Fair', 'Good', 'Very good', 'Excellent'];

  final _commentController = TextEditingController();
  int _rating = 0;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      setState(() => _error = 'Tap a star to choose your rating.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await ReviewService.submit(
      widget.session,
      rating: _rating,
      comment: _commentController.text,
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = widget.session;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Rate your session', style: text.headlineSmall),
              const SizedBox(height: 4),
              Text(
                '${s.skillTitle} with ${s.mentorName}',
                style: text.bodyLarge!.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 24),

              // Big tappable stars that bounce when chosen.
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final value = i + 1;
                  final on = value <= _rating;
                  return Semantics(
                    button: true,
                    selected: value == _rating,
                    label: '$value ${value == 1 ? 'star' : 'stars'}',
                    child: InkResponse(
                      onTap: _saving
                          ? null
                          : () => setState(() {
                              _rating = value;
                              _error = null;
                            }),
                      radius: 32,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: AnimatedScale(
                          scale: on ? 1.15 : 1,
                          duration: Motion.spatialFastDuration,
                          curve: Motion.spatialFast,
                          child: Icon(
                            on ? Icons.star_rounded : Icons.star_border_rounded,
                            size: 52,
                            color: on ? Colors.amber : scheme.outline,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: Motion.effectsFastDuration,
                child: Text(
                  _rating == 0 ? 'Tap a star' : _labels[_rating],
                  key: ValueKey(_rating),
                  textAlign: TextAlign.center,
                  style: text.titleMedium!.copyWith(
                    color: _rating == 0
                        ? scheme.onSurfaceVariant
                        : scheme.primary,
                  ),
                ),
              ),

              const SizedBox(height: 24),
              TextField(
                controller: _commentController,
                minLines: 2,
                maxLines: 5,
                maxLength: 500,
                enabled: !_saving,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Comment (optional)',
                  hintText: 'What went well? What could be better?',
                  alignLabelWithHint: true,
                  helperText:
                      'Shown on ${s.mentorName}\'s skill post with your name.',
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(AppTheme.cornerLarge),
                  ),
                  child: Text(
                    _error!,
                    style: text.bodyMedium!.copyWith(
                      color: scheme.onErrorContainer,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                child: _saving
                    ? SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: scheme.onSurface,
                        ),
                      )
                    : const Text('Submit rating'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
