import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/routes/middlewares/route_params_middleware.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('routeParamRedirect', () {
    test('a real day in the path stays', () {
      expect(routeParamRedirect(Routes.dayPattern, '/day/2026-12-11'), isNull);
    });

    test('a missing day stays allowed', () {
      expect(routeParamRedirect(Routes.healthEnergy, '/health/energy'), isNull);
      expect(routeParamRedirect(Routes.dayPattern, '/day'), isNull);
    });

    test('an impossible calendar day goes home', () {
      expect(
        routeParamRedirect(Routes.dayPattern, '/day/2026-13-01'),
        Routes.home,
      );
      expect(
        routeParamRedirect('/sleep/score/:dayKey', '/sleep/score/2026-02-30'),
        Routes.home,
      );
    });

    test('a day that is not a date goes home', () {
      expect(routeParamRedirect(Routes.dayPattern, '/day/abc'), Routes.home);
    });

    test('a query day is checked too', () {
      expect(
        routeParamRedirect(
          Routes.healthEnergy,
          '/health/energy?dayKey=2026-12-11',
        ),
        isNull,
      );
      expect(
        routeParamRedirect(
          Routes.healthEnergy,
          '/health/energy?dayKey=2026-13-01',
        ),
        Routes.home,
      );
    });

    test('a valid query id stays', () {
      expect(
        routeParamRedirect(
          Routes.sleepAdjust,
          '${Routes.sleepAdjust}?id=slp_01J&dayKey=2026-12-11',
        ),
        isNull,
      );
    });

    test('a query id of dot dot goes home', () {
      expect(
        routeParamRedirect(
          Routes.sleepAdjust,
          '${Routes.sleepAdjust}?id=..&dayKey=2026-12-11',
        ),
        Routes.home,
      );
      expect(
        routeParamRedirect(
          Routes.sleepAdjust,
          '${Routes.sleepAdjust}?id=a%2Fb&dayKey=2026-12-11',
        ),
        isNull,
      );
    });

    test('a path id is checked at its own pattern segment', () {
      expect(
        routeParamRedirect('/sleep/adjust/:id', '/sleep/adjust/slp_01J'),
        isNull,
      );
      expect(
        routeParamRedirect('/sleep/adjust/:id', '/sleep/adjust/%2E%2E'),
        Routes.home,
      );
      expect(
        routeParamRedirect('/sleep/adjust/:id', '/sleep/adjust/a%2Fb'),
        isNull,
      );
    });

    test('a query id is checked on any page', () {
      expect(
        routeParamRedirect(Routes.healthEnergy, '/health/energy?id=..'),
        Routes.home,
      );
    });
  });

  group('RouteParamsMiddleware', () {
    test('a malformed day returns home settings', () {
      final settings = RouteParamsMiddleware(
        Routes.dayPattern,
      ).redirect('/day/2026-13-01');

      expect(settings, isNotNull);
      expect(settings!.name, Routes.home);
    });

    test('a valid day keeps the route', () {
      final settings = RouteParamsMiddleware(
        Routes.dayPattern,
      ).redirect('/day/2026-12-11');

      expect(settings, isNull);
    });

    test('a malformed query parameter returns home settings', () {
      final settings = RouteParamsMiddleware(
        Routes.sleepAdjust,
      ).redirect('${Routes.sleepAdjust}?id=..&dayKey=2026-12-11');

      expect(settings, isNotNull);
      expect(settings!.name, Routes.home);
    });
  });
}
