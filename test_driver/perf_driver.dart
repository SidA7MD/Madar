import 'dart:convert';

import 'package:integration_test/integration_test_driver.dart';

/// flutter drive --profile --driver=test_driver/perf_driver.dart --target=integration_test/perf_test.dart
Future<void> main() => integrationDriver(
      responseDataCallback: (data) async {
        // ignore: avoid_print
        print('PERF ${jsonEncode(data)}');
        await writeResponseData(data, testOutputFilename: 'perf');
      },
    );
