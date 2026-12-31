import '../common/profile_photo.dart';
import '../../design.dart';
import 'package:flutter/material.dart';
import '../../worker_policy.dart';

class WorkerSurface extends StatelessWidget {
  final Widget child;
  final String? title;
  const WorkerSurface({super.key, required this.child, this.title});
  @override
  Widget build(BuildContext context) {
    return Theme(
        data: labourTheme,
        child: title == null
            ? child
            : Scaffold(
                appBar: AppBar(title: Text(title!)),
                body: SafeArea(child: WorkerWidth(child: child))));
  }
}

class WorkerWidth extends StatelessWidget {
  final Widget child;
  const WorkerWidth({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760), child: child));
}

class WorkerStatus extends StatelessWidget {
  final String value;
  const WorkerStatus(this.value, {super.key});
  @override
  Widget build(BuildContext context) => Text.rich(
      TextSpan(children: [
        TextSpan(
            text: '●  ',
            style: TextStyle(
                color: value == 'Available'
                    ? lime
                    : value == 'Busy'
                        ? Colors.amber
                        : muted)),
        TextSpan(text: value)
      ]),
      style: const TextStyle(fontWeight: FontWeight.w600));
}

class WorkerBio extends StatelessWidget {
  final Map<String, dynamic> data;
  final WorkerStats? stats;
  const WorkerBio(this.data, {super.key, this.stats});
  @override
  Widget build(BuildContext context) {
    final name = (data['name'] ?? '').toString().trim();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        ProfilePhoto(name: name, photo: data['workerPhoto'] as String?),
        const SizedBox(width: 18),
        Expanded(child: WorkerStatus(availability(data)))
      ]),
      const SizedBox(height: 18),
      Text(name.isEmpty ? 'Worker' : name,
          style: heading.copyWith(fontSize: 32)),
      Text(data['location']?.toString() ?? '', style: caption),
      if (stats != null) ...[const SizedBox(height: 16), stats!],
      const SizedBox(height: 24),
      const Divider(),
      for (final item in {
        'Skills': skillsOf(data).join('  /  '),
        'Experience': data['experience'],
        'About': data['about']
      }.entries)
        if ((item.value ?? '').toString().trim().isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.key.toUpperCase(), style: eyebrow),
                    const SizedBox(height: 5),
                    Text(item.value.toString(),
                        style: const TextStyle(fontSize: 17, height: 1.5))
                  ]))
    ]);
  }
}

class WorkerStats extends StatelessWidget {
  final int? completed, reviews;
  const WorkerStats(
      {super.key, required this.completed, required this.reviews});

  Widget metric(int? count, String label) => Text.rich(TextSpan(
          text: '${count ?? '—'} ',
          style: const TextStyle(
              color: lime, fontSize: 18, fontWeight: FontWeight.bold),
          children: [
            TextSpan(
                text: label,
                style: caption.copyWith(fontWeight: FontWeight.normal))
          ]));

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 24, runSpacing: 6, children: [
        metric(completed, completed == 1 ? 'Job completed' : 'Jobs completed'),
        metric(reviews, reviews == 1 ? 'Review' : 'Reviews'),
      ]);
}
