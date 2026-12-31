import '../common/main_navigation.dart';
import 'package:flutter/material.dart';
import '../../design.dart';
import 'worker_style.dart';
import 'available_jobs_screen.dart';
import 'worker_notifications_screen.dart';
import 'worker_profile_screen.dart';

class WorkerHomeScreen extends StatefulWidget {
  const WorkerHomeScreen({super.key});
  @override
  State<WorkerHomeScreen> createState() => _WorkerHomeScreenState();
}

class _WorkerHomeScreenState extends State<WorkerHomeScreen> {
  int selected = 0;
  static const titles = ['Find work', 'My jobs', 'Notifications', 'Profile'];

  @override
  Widget build(BuildContext context) => WorkerSurface(
      child: Scaffold(
          backgroundColor: ink,
          appBar: AppBar(
              title: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(titles[selected], style: heading)),
              actions: const [
                Padding(
                    padding: EdgeInsets.only(right: 18),
                    child: Wordmark(compact: true))
              ]),
          body: SafeArea(
              child: WorkerWidth(
                  child: IndexedStack(index: selected, children: const [
            AvailableJobsScreen(),
            AssignedWork(),
            WorkerNotificationsScreen(),
            WorkerProfileScreen()
          ]))),
          bottomNavigationBar: MainNavigation(
              worker: true,
              index: selected,
              onChange: (i) => setState(() => selected = i))));
}
