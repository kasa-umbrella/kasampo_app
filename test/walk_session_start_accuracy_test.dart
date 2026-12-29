import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:kasampo_app/core/constants/app_config.dart';
import 'package:kasampo_app/core/services/location_service.dart';
import 'package:kasampo_app/features/walk/domain/repositories/i_walk_session_repository.dart';
import 'package:kasampo_app/features/walk/providers/walk_providers.dart';
import 'package:kasampo_app/features/walk/providers/walk_session_notifier.dart';

class _FakeLocationService extends LocationService {
  _FakeLocationService(this.position, this.positionStream);

  final Position position;
  final Stream<Position> positionStream;

  @override
  Future<LocationPermissionResult> requestPermission() async =>
      LocationPermissionResult.granted;

  @override
  Future<bool> hasAlwaysPermission() async => true;

  @override
  Future<Position?> getCurrentPosition() async => position;

  @override
  Stream<Position> watchPosition() => positionStream;
}

class _TrackingRepository implements IWalkSessionRepository {
  final List<GeoPoint> points = [];

  @override
  Future<String> create(String userId, DateTime startedAt) async => 'session-1';

  @override
  Future<void> appendRoutePoints(String sessionId, List<GeoPoint> points) async {
    this.points.addAll(points);
  }

  @override
  Future<void> finish(
    String sessionId, {
    required DateTime endedAt,
    required double distanceMeters,
    required int durationSeconds,
  }) async {}
}

Position _position(double lat, double lng, double accuracy) => Position(
      latitude: lat,
      longitude: lng,
      timestamp: DateTime.now(),
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

void main() {
  late StreamController<Position> updates;
  late _TrackingRepository repo;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter_foreground_task/methods'),
      (call) async => switch (call.method) {
        'isRunningService' => false,
        'checkNotificationPermission' => 0,
        'requestNotificationPermission' => 0,
        _ => null,
      },
    );
    updates = StreamController<Position>();
    repo = _TrackingRepository();
    addTearDown(updates.close);
  });

  ProviderContainer makeContainer(Position initial) {
    final container = ProviderContainer(
      overrides: [
        locationServiceProvider
            .overrideWith((_) => _FakeLocationService(initial, updates.stream)),
        walkSessionRepositoryProvider.overrideWith((_) => repo),
        currentUidProvider.overrideWith((_) => 'test-uid'),
      ],
    );
    addTearDown(container.dispose);
    // 画面と同様に購読し続ける（購読がないと Riverpod が位置更新を一時停止する）
    container.listen(walkSessionProvider, (_, _) {});
    return container;
  }

  test('開始地点の精度が上限以内なら始点として記録する', () async {
    final container = makeContainer(
      _position(35.600, 139.600, AppConfig.maxGpsAccuracyMeters),
    );

    expect(await container.read(walkSessionProvider.notifier).start(), isTrue);

    expect(repo.points, [const GeoPoint(35.600, 139.600)]);
    expect(container.read(walkSessionProvider).routeSegments, [
      [const GeoPoint(35.600, 139.600)],
    ]);
  });

  test('開始地点の精度が不足していれば記録せず、最初の有効な位置を始点にする', () async {
    final container = makeContainer(
      _position(35.600, 139.600, AppConfig.maxGpsAccuracyMeters + 0.1),
    );
    final notifier = container.read(walkSessionProvider.notifier);

    expect(await notifier.start(), isTrue);

    final started = container.read(walkSessionProvider);
    expect(started.isActive, isTrue);
    expect(started.routeSegments, isEmpty);
    expect(repo.points, isEmpty);

    updates.add(_position(35.700, 139.700, 5));
    await pumpEventQueue();

    final updated = container.read(walkSessionProvider);
    expect(updated.routeSegments, [
      [const GeoPoint(35.700, 139.700)],
    ]);
    expect(updated.distanceMeters, 0);

    await notifier.finish();
    expect(repo.points, [const GeoPoint(35.700, 139.700)]);
  });
}
