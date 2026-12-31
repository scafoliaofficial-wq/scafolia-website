import '../../shared/form_error.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/customer_validation.dart';
import '../leads/inquiry_models.dart'
    show ServiceCategory, TooManyRequestsException;
import 'review_models.dart';
import 'review_repository.dart';
import 'widgets/star_rating.dart';
import '../../core/text/site_text.dart';
import '../../core/touch_text_menu.dart';

/// Opens the "Write a review" form as a bottom sheet (REV-04).
Future<void> showReviewForm(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => const ReviewForm(),
  );
}

/// Rating, name, city, service and comment. New reviews are saved as pending
/// and only appear on the site once approved.
class ReviewForm extends ConsumerStatefulWidget {
  const ReviewForm({super.key});

  @override
  ConsumerState<ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<ReviewForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _comment = TextEditingController();
  ServiceCategory _service = ServiceCategory.general;
  int _rating = 0;
  bool _ratingMissing = false;
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _comment.dispose();
    super.dispose();
  }

  String? _validateCity(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return tx('review_form.no_city');
    if (t.length > 100) return tx('review_form.long_city');
    return null;
  }

  String? _validateComment(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return tx('review_form.no_comment');
    if (t.length > maxReviewComment) {
      return tx('review_form.long_comment', {'max': maxReviewComment});
    }
    return null;
  }

  Future<void> _submit() async {
    final formOk = _formKey.currentState!.validate();
    setState(() => _ratingMissing = _rating == 0);
    if (!formOk || _rating == 0) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(reviewRepositoryProvider)
          .submit(
            ReviewSubmission(
              clientName: _name.text,
              locationCity: _city.text,
              serviceTag: _service.label,
              rating: _rating,
              comment: _comment.text,
            ),
          );
      if (mounted) setState(() => _sent = true);
    } on TooManyRequestsException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = tx('review_form.failed'));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + inset),
      child: SingleChildScrollView(
        child: _sent ? _success(context) : _form(context),
      ),
    );
  }

  Widget _success(BuildContext context) => Column(
    key: const Key('review-success'),
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.check_circle_outline, size: 48),
      const SizedBox(height: 12),
      Text(
        tx('review_form.thanks'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      Text(tx('review_form.thanks_text'), textAlign: TextAlign.center),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: () => Navigator.of(context).maybePop(),
        child: Text(tx('review_form.close')),
      ),
    ],
  );

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tx('review_form.title'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          Center(
            child: StarRatingInput(
              value: _rating,
              onChanged: (v) => setState(() {
                _rating = v;
                _ratingMissing = false;
              }),
            ),
          ),
          if (_ratingMissing)
            Center(child: FormErrorText(tx('review_form.no_rating'))),
          const SizedBox(height: 8),
          TextFormField(
            contextMenuBuilder: touchTextMenu,
            controller: _name,
            decoration: InputDecoration(labelText: tx('review_form.name')),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            validator: validateCustomerName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            contextMenuBuilder: touchTextMenu,
            controller: _city,
            decoration: InputDecoration(labelText: tx('review_form.city')),
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.addressCity],
            validator: _validateCity,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ServiceCategory>(
            initialValue: _service,
            decoration: InputDecoration(labelText: tx('review_form.service')),
            items: [
              for (final s in ServiceCategory.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (v) => setState(() => _service = v ?? _service),
          ),
          const SizedBox(height: 12),
          TextFormField(
            contextMenuBuilder: touchTextMenu,
            controller: _comment,
            decoration: InputDecoration(labelText: tx('review_form.comment')),
            minLines: 3,
            maxLines: 6,
            validator: _validateComment,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            FormErrorText(_error!),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _sending ? null : _submit,
            child: _sending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(tx('review_form.submit')),
          ),
        ],
      ),
    );
  }
}
