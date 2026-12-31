import '../common/main_navigation.dart';
import '../../design.dart';
import '../worker/worker_style.dart' show WorkerWidth;
import 'package:flutter/material.dart';
import 'worker_list_screen.dart';
import 'customer_notifications_screen.dart';
import 'profile_screen.dart';
import 'post_job_screen.dart';
import 'my_jobs_screen.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  int selectedIndex = 0;

  final TextEditingController searchController = TextEditingController();

  final List<Map<String, dynamic>> services = [
    {
      "name": "Plumber",
      "icon": Icons.plumbing,
    },
    {
      "name": "Electrician",
      "icon": Icons.electrical_services,
    },
    {
      "name": "Painter",
      "icon": Icons.format_paint,
    },
    {
      "name": "Cleaner",
      "icon": Icons.cleaning_services,
    },
    {
      "name": "Carpenter",
      "icon": Icons.handyman,
    },
    {
      "name": "Driver",
      "icon": Icons.drive_eta,
    },
    {"name": "AC Technician", "icon": Icons.ac_unit},
    {"name": "Mechanic", "icon": Icons.build_outlined},
    {"name": "Mason", "icon": Icons.construction},
  ];

  List<Map<String, dynamic>> filteredServices = [];

  @override
  void initState() {
    super.initState();

    filteredServices = services;

    searchController.addListener(searchService);
  }

  void searchService() {
    String value = searchController.text.toLowerCase();

    setState(() {
      if (value.isEmpty) {
        filteredServices = services;
      } else {
        filteredServices = services.where((service) {
          return service["name"].toString().toLowerCase().contains(value);
        }).toList();
      }
    });
  }

  @override
  void dispose() {
    searchController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: selectedIndex == 0 || selectedIndex == 1
          ? null
          : AppBar(
              title: FittedBox(
                  fit: BoxFit.scaleDown,
                  child:
                      Text(selectedIndex == 2 ? 'Notifications' : 'Profile')),
              actions: const [
                  Padding(
                      padding: EdgeInsets.only(right: 18),
                      child: Wordmark(compact: true))
                ]),
      bottomNavigationBar: MainNavigation(
          index: selectedIndex,
          onChange: (i) => setState(() => selectedIndex = i)),
      body: SafeArea(child: WorkerWidth(child: getBody())));
  Widget getBody() {
    if (selectedIndex == 1) return const MyJobsScreen();
    if (selectedIndex == 2) return const CustomerNotificationsScreen();
    if (selectedIndex == 3) return const ProfileScreen();
    return ServiceDirectory(
        controller: searchController,
        items: filteredServices,
        post: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const PostJobScreen())),
        select: (skill) => Navigator.push(context,
            MaterialPageRoute(builder: (_) => WorkerListScreen(skill: skill))));
  }
}

class ServiceDirectory extends StatelessWidget {
  final TextEditingController controller;
  final List<Map<String, dynamic>> items;
  final VoidCallback post;
  final ValueChanged<String> select;
  const ServiceDirectory(
      {super.key,
      required this.controller,
      required this.items,
      required this.post,
      required this.select});
  @override
  Widget build(BuildContext context) => ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: 22),
          children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 16, 0),
                child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Wordmark(),
                          FilledButton.icon(
                              style: FilledButton.styleFrom(
                                  minimumSize: const Size(48, 44),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 15, vertical: 10)),
                              onPressed: post,
                              icon: const Icon(Icons.add_rounded, size: 20),
                              label: const Text('Post job'))
                        ]))),
            Scene(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 34, 16, 22),
                    child: const Align(
                        alignment: Alignment.centerLeft,
                        child:
                            Text('Find local\nexpertise.', style: display)))),
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                          controller: controller,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                              hintText: 'Search services',
                              prefixIcon: const Icon(Icons.search_rounded),
                              filled: true,
                              fillColor: surface,
                              suffixIcon: controller.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: controller.clear,
                                      icon: const Icon(Icons.close)),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 16),
                              enabledBorder: OutlineInputBorder(
                                  borderSide: BorderSide.none,
                                  borderRadius: BorderRadius.circular(16)),
                              focusedBorder: OutlineInputBorder(
                                  borderSide: const BorderSide(color: lime),
                                  borderRadius: BorderRadius.circular(16)))),
                      const SizedBox(height: 28),
                      Row(children: [
                        Expanded(
                            child: Text(
                                controller.text.isEmpty
                                    ? 'Services'
                                    : 'Search results',
                                style: heading.copyWith(fontSize: 21))),
                        Text('${items.length}', style: caption)
                      ]),
                      const SizedBox(height: 10),
                      if (items.isEmpty)
                        const Padding(
                            padding: EdgeInsets.symmetric(vertical: 26),
                            child: Text(
                                'No services found. Try a different search.',
                                style: caption)),
                      LayoutBuilder(builder: (context, c) {
                        final columns = c.maxWidth > 560 &&
                                MediaQuery.textScalerOf(context).scale(16) < 21
                            ? 2
                            : 1;
                        return Wrap(spacing: 28, children: [
                          for (final item in items)
                            SizedBox(
                                width:
                                    (c.maxWidth - 28 * (columns - 1)) / columns,
                                child: Column(children: [
                                  const Divider(),
                                  InkWell(
                                      onTap: () => select(item['name']),
                                      child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 18),
                                          child: Row(children: [
                                            Icon(item['icon'],
                                                color: lime, size: 24),
                                            const SizedBox(width: 18),
                                            Expanded(
                                                child: Text(item['name'],
                                                    style: const TextStyle(
                                                        fontSize: 17,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        letterSpacing: -.3))),
                                            const Icon(
                                                Icons.arrow_outward_rounded,
                                                size: 18,
                                                color: muted)
                                          ])))
                                ]))
                        ]);
                      })
                    ]))
          ]);
}
