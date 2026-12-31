import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../design.dart';

const reportReasons = [
  'Fake job',
  'Spam or duplicate',
  'Suspicious payment request',
  'Unsafe or misleading',
  'Other'
];

const workerReasons = [
  'Worker did not arrive',
  'Poor quality of work',
  'Unprofessional behaviour',
  'Requested extra payment',
  'Fraud or misconduct',
  'Other'
];

bool canReportWorker(Map<String, dynamic> job, String uid) {
  final worker = job['workerId'];
  return uid.isNotEmpty &&
      uid == job['customerId'] &&
      worker is String &&
      worker.isNotEmpty &&
      worker != uid &&
      const ['assigned', 'completed', 'cancelled'].contains(job['status']);
}

class ReportButton extends StatefulWidget {
  const ReportButton(
      {super.key,
      required this.jobId,
      required this.reporterId,
      this.reportedWorkerId,
      this.workerName});
  final String jobId, reporterId;
  final String? reportedWorkerId, workerName;
  @override
  State<ReportButton> createState() => _ReportButtonState();
}

class _ReportButtonState extends State<ReportButton> {
  bool busy = false, sent = false;

  Future<void> report() async {
    final result = await showDialog<(String, String)>(
        context: context,
        builder: (_) => ReportDialog(
            worker: widget.reportedWorkerId != null,
            workerName: widget.workerName));
    if (result == null || !mounted) return;
    setState(() => busy = true);
    try {
      await FirebaseFirestore.instance
          .collection('jobReports')
          .doc('${widget.jobId}_${widget.reporterId}')
          .set({
        'jobId': widget.jobId,
        if (widget.reportedWorkerId != null)
          'reportedWorkerId': widget.reportedWorkerId,
        'reporterId': widget.reporterId,
        'reason': result.$1,
        'details': result.$2,
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp()
      });
      if (mounted) setState(() => sent = true);
    } on FirebaseException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.code == 'permission-denied'
                ? 'Report unavailable. You can report each job only once.'
                : 'Could not send the report. Please retry.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
      onPressed: busy || sent ? null : report,
      icon: Icon(sent ? Icons.check : Icons.flag_outlined),
      label: Text(sent
          ? 'Sent for admin review'
          : busy
              ? 'Sending…'
              : widget.reportedWorkerId != null
                  ? 'Report worker'
                  : 'Report job'));
}

class ReportDialog extends StatefulWidget {
  const ReportDialog({super.key, this.worker = false, this.workerName});
  final bool worker;
  final String? workerName;
  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> {
  String? reason;
  String details = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
          scrollable: true,
          title: Text(widget.worker ? 'Report worker' : 'Report job'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.workerName?.trim().isNotEmpty == true)
              Text(widget.workerName!),
            const Text(
                'Only the administrator can review this report. Include no private contact or payment details.',
                style: caption),
            DropdownButtonFormField<String>(
                isExpanded: true,
                hint: const Text('Choose a reason'),
                items: [
                  for (final r
                      in (widget.worker ? workerReasons : reportReasons))
                    DropdownMenuItem(
                        value: r,
                        child: Text(r, overflow: TextOverflow.ellipsis))
                ],
                onChanged: (v) => setState(() => reason = v)),
            TextField(
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                decoration:
                    const InputDecoration(labelText: 'Details (optional)'),
                onChanged: (v) => details = v.trim()),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: reason == null
                    ? null
                    : () => Navigator.pop(context, (reason!, details)),
                child: const Text('Send report'))
          ]);
}
