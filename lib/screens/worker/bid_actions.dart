import 'package:flutter/material.dart';
import '../../bid_policy.dart';
import '../../services/bid_service.dart';

class BidActions extends StatefulWidget {
  final String id;
  final BidData bid;
  const BidActions({super.key, required this.id, required this.bid});
  @override
  State<BidActions> createState() => _BidActionsState();
}

class _BidActionsState extends State<BidActions> {
  bool busy = false;
  Future<void> change(bool withdraw) async {
    final original = widget.bid;
    final id = widget.id;
    final messenger = ScaffoldMessenger.of(context);
    (String, String)? edits;
    if (withdraw) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('Withdraw bid?'),
                  content: Text(
                      'Remove your PKR ${original["amount"]} offer? You cannot bid again on this job.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Keep bid')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Withdraw'))
                  ]));
      if (ok != true) return;
    } else {
      edits = await showDialog<(String, String)>(
          context: context, builder: (_) => EditOffer(original));
      if (edits == null) return;
    }
    if (!mounted || widget.id != id) return;
    setState(() => busy = true);
    String text = withdraw ? 'Bid withdrawn' : 'Bid updated';
    try {
      await BidService()
          .revise(id, original, amount: edits?.$1, message: edits?.$2);
    } catch (e) {
      text = e is StateError
          ? e.message
          : 'Unable to change your bid. Check the job and retry.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(text)));
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(children: [
        TextButton.icon(
            onPressed: busy ? null : () => change(false),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit bid')),
        TextButton(
            onPressed: busy ? null : () => change(true),
            child: const Text('Withdraw bid'))
      ]);
}

class EditOffer extends StatelessWidget {
  final BidData bid;
  const EditOffer(this.bid, {super.key});
  @override
  Widget build(BuildContext context) {
    final form = GlobalKey<FormState>();
    var price = bid['amount'].toString(),
        note = (bid['message'] ?? '').toString();
    return AlertDialog(
        scrollable: true,
        title: const Text('Edit bid'),
        content: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                  initialValue: price,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Price (PKR)'),
                  validator: (v) => validOffer(v?.trim() ?? '')
                      ? null
                      : 'Enter a positive price',
                  onSaved: (v) => price = v!.trim()),
              TextFormField(
                  initialValue: note,
                  maxLength: 1000,
                  maxLines: 4,
                  minLines: 2,
                  decoration: const InputDecoration(labelText: 'Message'),
                  validator: (v) =>
                      (v?.length ?? 0) > 1000 ? 'Shorten your message' : null,
                  onSaved: (v) => note = v!.trim())
            ])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  form.currentState!.save();
                  Navigator.pop(context, (price, note));
                }
              },
              child: const Text('Save bid'))
        ]);
  }
}
