import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/data/models/personal_best.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import '../../../support/test_server.dart';

void main() {
  test('a best of a kind this app does not know is skipped', () async {
    final dio = Dio();
    DioAdapter(dio: dio).onGet(
      RegExp('/api/bests'),
      (server) => server.reply(200, {
        'bests': [
          {
            'kind': 'longestSwim',
            'value': 1500,
            'unit': 'm',
            'dayKey': '2026-11-20',
            'activityId': 'act_00S',
            'label': null,
          },
          {
            'kind': 'mostSteps',
            'value': 18420,
            'unit': 'steps',
            'dayKey': '2026-10-04',
            'activityId': null,
            'label': null,
          },
        ],
      }),
    );

    final bests = await ActivitiesService(testServer(), dio: dio).fetchBests();

    expect(bests.map((best) => best.kind), [BestKind.mostSteps]);
  });
}
