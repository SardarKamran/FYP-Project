import 'package:flutter/material.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment:
            MainAxisAlignment.center,
            children: [

              Icon(
                Icons.home_repair_service,
                size: 120,
                color: Colors.blue,
              ),

              SizedBox(height: 30),

              Text(
                "LabourLink",
                style: TextStyle(
                  fontSize: 35,
                  fontWeight: FontWeight.bold,
                ),
              ),

              SizedBox(height: 10),

              Text(
                "Hire Smart, Work Smart",
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.grey,
                ),
              ),

              SizedBox(height: 60),

              ElevatedButton(
                onPressed: () {},

                child: Text(
                  "Get Started",
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}