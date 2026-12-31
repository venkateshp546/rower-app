import 'package:flutter/material.dart';
import 'package:health/health.dart';

void main() => runApp(const MaterialApp(home: HealthTest()));

class HealthTest extends StatefulWidget {
  const HealthTest({super.key});
  @override
  State<HealthTest> createState() => _HealthTestState();
}

class _HealthTestState extends State<HealthTest> {
  String _status = 'Not tested yet';

  Future<void> _connect() async {
    setState(() => _status = 'Requesting...');
    try {
      final health = Health();
      await health.configure();
      final ok = await health.requestAuthorization(
        [HealthDataType.STEPS],
        permissions: [HealthDataAccess.READ_WRITE],
      );
      setState(() => _status = ok
          ? 'Request completed. Did the Apple Health sheet appear?'
          : 'Request failed (HealthKit not allowed by signing?)');
    } catch (e) {
      setState(() => _status = 'Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Rower Test')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                  onPressed: _connect,
                  child: const Text('Connect Apple Health')),
              const SizedBox(height: 24),
              SelectableText(_status, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
