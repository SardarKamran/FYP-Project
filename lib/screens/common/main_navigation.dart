import 'package:flutter/material.dart';
import '../../design.dart';
import 'notification_screen.dart';

class MainNavigation extends StatelessWidget {
  final int index;
  final bool worker;
  final ValueChanged<int> onChange;
  const MainNavigation(
      {super.key,
      required this.index,
      required this.onChange,
      this.worker = false});
  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 480;
    final names = [
      worker ? 'Explore' : 'Home',
      worker ? 'My jobs' : 'Jobs',
      'Alerts',
      'Profile'
    ];
    final icons = [
      worker ? Icons.search_rounded : Icons.home_outlined,
      Icons.work_outline_rounded,
      Icons.notifications_none,
      Icons.person_outline_rounded
    ];
    return DecoratedBox(
        decoration: const BoxDecoration(
            color: Color(0xff0D1724),
            border: Border(top: BorderSide(color: rule))),
        child: SafeArea(
            top: false,
            child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Row(children: [
                      for (int i = 0; i < 4; i++)
                        Expanded(
                            child: Semantics(
                                selected: index == i,
                                button: true,
                                child: InkWell(
                                    onTap: () => onChange(i),
                                    child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AnimatedContainer(
                                              duration: const Duration(
                                                  milliseconds: 180),
                                              width: index == i ? 32 : 0,
                                              height: 3,
                                              color: lime),
                                          SizedBox(height: compact ? 4 : 10),
                                          if (i == 2)
                                            AlertIcon(
                                                color:
                                                    index == i ? lime : muted)
                                          else
                                            Icon(icons[i],
                                                color:
                                                    index == i ? lime : muted),
                                          const SizedBox(height: 3),
                                          FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(names[i],
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: index == i
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                      color: index == i
                                                          ? lime
                                                          : muted))),
                                          SizedBox(height: compact ? 4 : 10)
                                        ]))))
                    ])))));
  }
}
