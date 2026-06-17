import 'dart:math';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'monitoring_stop_model.dart';

class BusMovementPhase {
  static const String toStart = 'toStart';
  static const String outbound = 'outbound';
  static const String inbound = 'inbound';

  static bool isValid(String value) {
    return value == toStart || value == outbound || value == inbound;
  }
}

class MonitoringBusModel {
  final String busNumber;
  final String routeNumber;
  final String routeName;
  final String category;
  final Color color;
  final bool isCircular;

  /// Точки выезда со стоянки/из парка к первой остановке.
  List<LatLng> garagePathPoints;

  /// Прямое направление от первой конечной к последней.
  List<LatLng> outboundRoutePoints;

  /// Обратное направление от последней конечной к первой.
  List<LatLng> inboundRoutePoints;

  /// Активный путь, который сейчас должен показываться на карте.
  List<LatLng> routePoints;

  final List<MonitoringStopModel> garageStops;
  final List<MonitoringStopModel> outboundStops;
  final List<MonitoringStopModel> inboundStops;

  List<MonitoringStopModel> stops;
  LatLng currentPosition;

  String movementPhase;
  bool roadLoaded;

  /// Для каждого направления отдельно запоминаем, что путь уже построен по дорогам.
  final Set<String> roadLoadedPhases;

  int _currentIndex = 0;
  DateTime _lastMoveTime = DateTime.now();

  static const double _speedMetersPerSecond = 12.0;

  MonitoringBusModel({
    required this.busNumber,
    required this.routeNumber,
    required this.routeName,
    required this.category,
    required this.color,
    required List<LatLng> routePoints,
    List<LatLng>? returnRoutePoints,
    List<LatLng>? garagePathPoints,
    List<MonitoringStopModel>? stops,
    List<MonitoringStopModel>? returnStops,
    this.isCircular = false,
    bool isReturnDirection = false,
    this.roadLoaded = false,
  })  : outboundRoutePoints = List<LatLng>.from(routePoints),
        inboundRoutePoints = List<LatLng>.from(
          returnRoutePoints ?? routePoints.reversed.toList(),
        ),
        garagePathPoints = _prepareGaragePath(
          garagePathPoints,
          routePoints,
        ),
        outboundStops = _prepareStops(
          routeNumber: routeNumber,
          routeName: routeName,
          routePoints: routePoints,
          suppliedStops: stops,
          isReturnDirection: false,
        ),
        inboundStops = returnStops != null && returnStops.isNotEmpty
            ? List<MonitoringStopModel>.from(returnStops)
            : _prepareStops(
          routeNumber: routeNumber,
          routeName: routeName,
          routePoints: returnRoutePoints ?? routePoints.reversed.toList(),
          suppliedStops: stops == null
              ? null
              : List<MonitoringStopModel>.from(stops.reversed),
          isReturnDirection: false,
        ),
        garageStops = _prepareGarageStops(
          garagePathPoints,
          routePoints,
        ),
        movementPhase = isReturnDirection
            ? BusMovementPhase.inbound
            : BusMovementPhase.outbound,
        routePoints = isReturnDirection
            ? List<LatLng>.from(returnRoutePoints ?? routePoints.reversed)
            : List<LatLng>.from(routePoints),
        stops = isReturnDirection
            ? (returnStops != null && returnStops.isNotEmpty
            ? List<MonitoringStopModel>.from(returnStops)
            : _prepareStops(
          routeNumber: routeNumber,
          routeName: routeName,
          routePoints: returnRoutePoints ?? routePoints.reversed.toList(),
          suppliedStops: stops == null
              ? null
              : List<MonitoringStopModel>.from(stops.reversed),
          isReturnDirection: false,
        ))
            : _prepareStops(
          routeNumber: routeNumber,
          routeName: routeName,
          routePoints: routePoints,
          suppliedStops: stops,
          isReturnDirection: false,
        ),
        currentPosition = isReturnDirection
            ? (returnRoutePoints ?? routePoints.reversed.toList()).first
            : routePoints.first,
        roadLoadedPhases = <String>{};

  MonitoringBusModel._copy({
    required this.busNumber,
    required this.routeNumber,
    required this.routeName,
    required this.category,
    required this.color,
    required this.isCircular,
    required this.garagePathPoints,
    required this.outboundRoutePoints,
    required this.inboundRoutePoints,
    required this.routePoints,
    required this.garageStops,
    required this.outboundStops,
    required this.inboundStops,
    required this.stops,
    required this.currentPosition,
    required this.movementPhase,
    required int currentIndex,
    required this.roadLoaded,
    required Set<String> roadLoadedPhases,
  })  : roadLoadedPhases = Set<String>.from(roadLoadedPhases),
        _currentIndex = currentIndex;

  bool get isReturnDirection => movementPhase == BusMovementPhase.inbound;

  static List<LatLng> _prepareGaragePath(
      List<LatLng>? suppliedGaragePath,
      List<LatLng> routePoints,
      ) {
    if (suppliedGaragePath != null && suppliedGaragePath.length >= 2) {
      return List<LatLng>.from(suppliedGaragePath);
    }

    if (routePoints.isEmpty) return const [];

    return [routePoints.first, routePoints.first];
  }

  static List<MonitoringStopModel> _prepareGarageStops(
      List<LatLng>? suppliedGaragePath,
      List<LatLng> routePoints,
      ) {
    final path = _prepareGaragePath(suppliedGaragePath, routePoints);

    if (path.length < 2) return const [];

    return [
      MonitoringStopModel(
        name: 'Стоянка автобуса',
        position: path.first,
      ),
      MonitoringStopModel(
        name: 'Первая остановка маршрута',
        position: path.last,
      ),
    ];
  }

  static List<MonitoringStopModel> _prepareStops({
    required String routeNumber,
    required String routeName,
    required List<LatLng> routePoints,
    required List<MonitoringStopModel>? suppliedStops,
    required bool isReturnDirection,
  }) {
    final preparedStops = suppliedStops != null && suppliedStops.isNotEmpty
        ? suppliedStops
        : _generateStops(routeNumber, routeName, routePoints);

    return isReturnDirection
        ? List<MonitoringStopModel>.from(preparedStops.reversed)
        : List<MonitoringStopModel>.from(preparedStops);
  }

  static const Map<String, List<String>> _defaultStopNamesByRoute = {
    '1': [
      'Наличная ул.',
      'Малый пр. В.О.',
      'Гаванская ул.',
      'Средний пр. В.О.',
      '22-23-я линии В.О.',
      'Большой пр. В.О.',
      'Университетская наб.',
      'Биржевой мост',
      'пр. Добролюбова',
      'Большая Пушкарская ул.',
      'Каменноостровский пр.',
      'Торжковская ул.',
      'Новосибирская ул.',
    ],
    '9': [
      'Автобусная ул.',
      'Вербная ул.',
      'Репищева ул.',
      'Парашютная ул.',
      'пр. Сизова',
      'пр. Испытателей',
      'ст. м. «Пионерская»',
      '2-й Муринский пр.',
      'пр. Тореза',
      'пл. Мужества',
    ],
    '19': [
      'Платформа Новая Деревня',
      'ул. Генерала Хрулёва',
      'Коломяжский пр.',
      'Парашютная ул.',
      'ул. Маршала Новикова',
      'пр. Испытателей',
      'Серебристый бульвар',
      'Богатырский пр.',
      'Коломяжский пр.',
      'Платформа Новая Деревня',
    ],
    '40': [
      'Автобусная ул.',
      'Коломяжский пр.',
      'ст. м. «Комендантский проспект»',
      'ст. м. «Пионерская»',
      'Светлановская пл.',
      '2-й Муринский пр.',
      'Тихорецкий пр.',
      'пр. Просвещения',
      'пр. Культуры',
    ],
    '76': [
      'Площадь Восстания',
      'Лиговский пр.',
      'Невский пр.',
      'Садовая ул.',
      'наб. Лебяжьей канавки',
      'Троицкий мост',
      'Каменноостровский пр.',
      'Большая Пушкарская ул.',
      'Ждановская наб.',
      'Новоладожская ул.',
      'Ушаковский мост',
      'Приморский пр.',
      'ул. Савушкина',
    ],
    '86': [
      'АС «Улица Жени Егоровой»',
      'ул. Жени Егоровой',
      'Выборгское шоссе',
      'ст. м. «Озерки»',
      'пр. Тореза',
      'пл. Мужества',
    ],
    '93': [
      'АС «Лахтинский разлив»',
      'Школьная ул.',
      'ул. Савушкина',
      'ст. м. «Беговая»',
      'Яхтенная ул.',
      'Богатырский пр.',
      'пр. Испытателей',
      'ст. м. «Пионерская»',
      'Светлановская пл.',
      'пр. Энгельса',
      'пр. Тореза',
      'Северный пр.',
      'пр. Культуры',
    ],
    '123': [
      'АС «Улица Жени Егоровой»',
      'ул. Жени Егоровой',
      'Выборгское шоссе',
      'пр. Луначарского',
      'ул. Есенина',
      'Северный пр.',
      'ст. м. «Академическая»',
      'Гражданский пр.',
      'пр. Непокорённых',
      'Индустриальный пр.',
      'пр. Косыгина',
      'Заневский пр.',
      'ст. м. «Ладожская»',
    ],
    '127': [
      'Автобусная ул.',
      'Коломяжский пр.',
      'ст. м. «Пионерская»',
      'пр. Испытателей',
      'Гаккелевская ул.',
      'ст. м. «Комендантский проспект»',
      'Комендантский пр.',
      'Арцеуловская аллея',
    ],
    '128': [
      'Наличная ул.',
      'ст. м. «Приморская»',
      'Новосмоленская наб.',
      'ул. Кораблестроителей',
      'Малый пр. В.О.',
      '8-9-я линии В.О.',
      'ст. м. «Василеостровская»',
      'наб. Макарова',
      'Тучков мост',
      'пр. Добролюбова',
      'Большая Пушкарская ул.',
      'Каменноостровский пр.',
      'ст. м. «Петроградская»',
      'Павловская ул.',
    ],
    '134': [
      'АС «Лахтинский разлив»',
      'Школьная ул.',
      'ул. Савушкина',
      'Яхтенная ул.',
      'ул. Оптиков',
      'Туристская ул.',
      'Богатырский пр.',
      'Планерная ул.',
      'Камышовая ул.',
      'Гаккелевская ул.',
      'ст. м. «Комендантский проспект»',
      'Репищева ул.',
      'Вербная ул.',
      'Новоколомяжский пр.',
      'ул. Щербакова',
    ],
    '143': [
      'АС «Улица Жени Егоровой»',
      'ул. Жени Егоровой',
      'Суздальский пр.',
      'пр. Просвещения',
      'ст. м. «Проспект Просвещения»',
      'пр. Художников',
      'Поэтический бульвар',
      'ул. Руднева',
      'пр. Луначарского',
      'Светлановский пр.',
      'Тихорецкий пр.',
      'ул. Гидротехников',
      'ст. м. «Политехническая»',
    ],
    '154': [
      'ст. м. «Старая Деревня»',
      'Торфяная дорога',
      'ул. Оптиков',
      'Планерная ул.',
      'Долгоозёрная ул.',
      'Парашютная ул.',
      'Шуваловский пр.',
    ],
    '171': [
      'АС «Улица Жени Егоровой»',
      'ул. Жени Егоровой',
      'Суздальский пр.',
      'пр. Королёва',
      'Долгоозёрная ул.',
      'Парашютная ул.',
      'Репищева ул.',
      'Вербная ул.',
      'Коломяжский пр.',
      'ст. м. «Пионерская»',
      'Кантемировская ул.',
      'АО «Климов»',
    ],
    '172': [
      'АС «Репищева улица»',
      'Репищева ул.',
      'Вербная ул.',
      'ул. Генерала Хрулёва',
      'Коломяжский пр.',
      'ст. м. «Пионерская»',
      'Богатырский пр.',
      'Яхтенная ул.',
      'ул. Оптиков',
      'Туристская ул.',
      'Гаккелевская ул.',
      'ст. м. «Комендантский проспект»',
    ],
    '180': [
      'АС «Улица Жени Егоровой»',
      'ул. Жени Егоровой',
      'пр. Просвещения',
      'пр. Энгельса',
      'Суздальский пр.',
      'Дорога в Каменку',
      'ул. Полевая Садовая',
      'Каменка',
    ],
    '184': [
      'Улица Шаврова',
      'Комендантский пр.',
      'Долгоозёрная ул.',
      'Планерная ул.',
      'Глухарская ул.',
      'Парашютная ул.',
      'Дорога в Каменку',
      'Выборгское шоссе',
      'АС «Улица Жени Егоровой»',
    ],
    '198': [
      'АС «Улица Жени Егоровой»',
      'ул. Жени Егоровой',
      'Суздальский пр.',
      'ул. Композиторов',
      'пр. Просвещения',
      'ул. Демьяна Бедного',
      'Суздальский пр.',
      'пр. Энгельса',
      'ул. Михаила Дудина',
      'ст. м. «Парнас»',
    ],
    '221': [
      'ст. м. «Пионерская»',
      'Коломяжский пр.',
      'Парашютная ул.',
      'Дорога в Каменку',
      'Михайловская дорога',
      'Северное кладбище',
    ],
    '397': [
      'ст. м. «Проспект Просвещения»',
      'пр. Просвещения',
      'пр. Энгельса',
      'Выборгское шоссе',
      'ул. Первого Мая',
      'ул. Ленина',
      'СПК «Пригородный»',
    ],
    '398': [
      'Станция Парголово',
      'Выборгское шоссе',
      'Ленинградская ул.',
      'Песочный',
      'Краснофлотская ул.',
      'Платформа Песочная',
    ],
    '1Мб': [
      'АС «Проспект Маршала Жукова»',
      'Автово',
      'Балтийская',
      'Площадь Восстания',
      'ст. м. «Чернышевская»',
    ],
    '2Мб': [
      'АС «Улица Жени Егоровой»',
      'Озерки',
      'Петроградская',
      'Невский проспект',
      'Технологический институт',
      'Новокузнецкая ул.',
    ],
    '5М': [
      'Линия М5',
      'Проспект Просвещения',
      'Комендантский проспект',
      'Старая Деревня',
      'Адмиралтейская',
      'Звенигородская',
      'Международная',
      'Шушары',
    ],
  };

  static List<MonitoringStopModel> _generateStops(
      String routeNumber,
      String routeName,
      List<LatLng> points,
      ) {
    if (points.isEmpty) return const [];

    final routeStopNames = _defaultStopNamesByRoute[routeNumber];

    if (routeStopNames != null && routeStopNames.isNotEmpty) {
      return List.generate(points.length, (index) {
        final safeIndex = index.clamp(0, routeStopNames.length - 1).toInt();
        return MonitoringStopModel(
          name: routeStopNames[safeIndex],
          position: points[index],
        );
      });
    }

    final parts = routeName.split('→');
    final startName = parts.first.trim();
    final endName = parts.length > 1 ? parts.last.trim() : routeName.trim();

    return List.generate(points.length, (index) {
      String name;
      if (index == 0) {
        name = startName;
      } else if (index == points.length - 1) {
        name = endName;
      } else {
        name = '$startName — $endName';
      }

      return MonitoringStopModel(
        name: name,
        position: points[index],
      );
    });
  }

  String get directionTitle {
    switch (movementPhase) {
      case BusMovementPhase.toStart:
        return 'Прямое направление';
      case BusMovementPhase.inbound:
        return 'Обратное направление';
      case BusMovementPhase.outbound:
      default:
        return 'Прямое направление';
    }
  }

  String get locationDescription {
    if (stops.isEmpty) return 'Следующая остановка: не определена';

    return 'Следующая остановка: $nextStopName';
  }

  String get previousStopName {
    if (stops.isEmpty) return 'не определена';

    final currentRouteIndex = _currentIndex.clamp(0, routePoints.length - 1);
    var previousStopIndex = 0;

    for (int i = 0; i < stops.length; i++) {
      final stopRouteIndex = _nearestRoutePointIndex(stops[i].position);

      if (stopRouteIndex <= currentRouteIndex) {
        previousStopIndex = i;
      } else {
        break;
      }
    }

    return stops[previousStopIndex].name;
  }

  String get nextStopName {
    if (stops.isEmpty) return 'не определена';

    final currentRouteIndex = _currentIndex.clamp(0, routePoints.length - 1);

    for (final stop in stops) {
      final stopRouteIndex = _nearestRoutePointIndex(stop.position);

      if (stopRouteIndex > currentRouteIndex) {
        return stop.name;
      }
    }

    return stops.last.name;
  }

  List<LatLng> getWaypointsForCurrentPhase() {
    return getWaypointsForPhase(movementPhase);
  }

  List<LatLng> getWaypointsForPhase(String phase) {
    switch (phase) {
      case BusMovementPhase.toStart:
        return outboundStops.isNotEmpty
            ? outboundStops.map((stop) => stop.position).toList()
            : outboundRoutePoints;
      case BusMovementPhase.inbound:
        return inboundStops.isNotEmpty
            ? inboundStops.map((stop) => stop.position).toList()
            : inboundRoutePoints;
      case BusMovementPhase.outbound:
      default:
        return outboundStops.isNotEmpty
            ? outboundStops.map((stop) => stop.position).toList()
            : outboundRoutePoints;
    }
  }

  List<LatLng> get displayRoutePoints => routePoints;

  List<MonitoringStopModel> get displayStops => stops;

  bool isRoadLoadedForPhase(String phase) {
    return roadLoadedPhases.contains(phase);
  }

  void markRoadLoadedForPhase(String phase) {
    if (!BusMovementPhase.isValid(phase)) return;
    roadLoadedPhases.add(phase);
    roadLoaded = isRoadLoadedForPhase(movementPhase);
  }

  int _nearestRoutePointIndex(LatLng point) {
    if (routePoints.isEmpty) return 0;

    final distance = const Distance();

    int nearestIndex = 0;
    double minDistance = distance.as(
      LengthUnit.Meter,
      point,
      routePoints.first,
    );

    for (int i = 1; i < routePoints.length; i++) {
      final currentDistance = distance.as(
        LengthUnit.Meter,
        point,
        routePoints[i],
      );

      if (currentDistance < minDistance) {
        minDistance = currentDistance;
        nearestIndex = i;
      }
    }

    return nearestIndex;
  }

  void updateExternalPosition(
      LatLng position, {
        String? movementPhase,
      }) {
    if (movementPhase != null &&
        BusMovementPhase.isValid(movementPhase) &&
        movementPhase != this.movementPhase) {
      setMovementPhase(movementPhase, keepCurrentPosition: true);
    }

    currentPosition = position;
    _currentIndex = _nearestRoutePointIndex(position);
    _lastMoveTime = DateTime.now();
  }

  void setMovementPhase(
      String phase, {
        bool keepCurrentPosition = false,
      }) {
    if (!BusMovementPhase.isValid(phase)) return;

    final normalizedPhase = phase == BusMovementPhase.toStart
        ? BusMovementPhase.outbound
        : phase;

    final previousPosition = currentPosition;

    movementPhase = normalizedPhase;

    switch (normalizedPhase) {
      case BusMovementPhase.inbound:
        routePoints = List<LatLng>.from(inboundRoutePoints);
        stops = List<MonitoringStopModel>.from(inboundStops);
        break;
      case BusMovementPhase.outbound:
      default:
        routePoints = List<LatLng>.from(outboundRoutePoints);
        stops = List<MonitoringStopModel>.from(outboundStops);
        break;
    }

    _currentIndex = 0;
    currentPosition = keepCurrentPosition ? previousPosition : routePoints.first;
    roadLoaded = isRoadLoadedForPhase(normalizedPhase);
    _lastMoveTime = DateTime.now();
  }

  /// Сбрасывает автобус в начальную точку прямого направления перед новой
  /// сменой водителя. Метод работает для всех автобусов, включая шаблоны из
  /// MockData и автобусы, загруженные из Firebase, потому что все они
  /// представлены этой моделью.
  void resetForNewShift() {
    setMovementPhase(BusMovementPhase.outbound);
  }

  void updateRoutePoints(List<LatLng> newPoints) {
    updateRoutePointsForPhase(movementPhase, newPoints);
  }

  void updateRoutePointsForPhase(String phase, List<LatLng> newPoints) {
    if (newPoints.length < 2 || !BusMovementPhase.isValid(phase)) return;

    final normalizedPhase = phase == BusMovementPhase.toStart
        ? BusMovementPhase.outbound
        : phase;

    switch (normalizedPhase) {
      case BusMovementPhase.inbound:
        inboundRoutePoints = List<LatLng>.from(newPoints);
        break;
      case BusMovementPhase.outbound:
      default:
        outboundRoutePoints = List<LatLng>.from(newPoints);
        break;
    }

    markRoadLoadedForPhase(normalizedPhase);

    if (normalizedPhase == movementPhase) {
      routePoints = List<LatLng>.from(newPoints);
      _currentIndex = _nearestRoutePointIndex(currentPosition);
    }

    _lastMoveTime = DateTime.now();
  }

  void moveSmooth() {
    if (routePoints.length < 2) return;

    final now = DateTime.now();
    final deltaSeconds = now.difference(_lastMoveTime).inMilliseconds / 1000;
    _lastMoveTime = now;

    double distanceToMove = _speedMetersPerSecond * deltaSeconds;
    final distance = const Distance();

    while (distanceToMove > 0 && routePoints.length > 1) {
      if (_currentIndex >= routePoints.length - 1) {
        _switchToNextPhase();
        continue;
      }

      final target = routePoints[_currentIndex + 1];

      final segmentDistance = distance.as(
        LengthUnit.Meter,
        currentPosition,
        target,
      );

      if (segmentDistance < 0.1) {
        currentPosition = target;
        _currentIndex++;
        continue;
      }

      if (segmentDistance <= distanceToMove) {
        currentPosition = target;
        distanceToMove -= segmentDistance;
        _currentIndex++;
      } else {
        final ratio = distanceToMove / segmentDistance;

        final newLatitude = currentPosition.latitude +
            (target.latitude - currentPosition.latitude) * ratio;

        final newLongitude = currentPosition.longitude +
            (target.longitude - currentPosition.longitude) * ratio;

        currentPosition = LatLng(newLatitude, newLongitude);
        distanceToMove = 0;
      }
    }
  }

  void _switchToNextPhase() {
    final oldPosition = currentPosition;

    if (movementPhase == BusMovementPhase.outbound ||
        movementPhase == BusMovementPhase.toStart) {
      if (isCircular) {
        movementPhase = BusMovementPhase.outbound;
        routePoints = List<LatLng>.from(outboundRoutePoints);
        stops = List<MonitoringStopModel>.from(outboundStops);
      } else {
        movementPhase = BusMovementPhase.inbound;
        routePoints = List<LatLng>.from(inboundRoutePoints);
        stops = List<MonitoringStopModel>.from(inboundStops);
      }
    } else {
      movementPhase = BusMovementPhase.outbound;
      routePoints = List<LatLng>.from(outboundRoutePoints);
      stops = List<MonitoringStopModel>.from(outboundStops);
    }

    currentPosition = routePoints.first;

    final jumpDistance = const Distance().as(
      LengthUnit.Meter,
      oldPosition,
      currentPosition,
    );

    if (jumpDistance > 35) {
      // Защита от видимого телепорта: оставляем автобус в текущей точке,
      // а ближайший индекс пересчитываем по новому направлению.
      currentPosition = oldPosition;
    }

    _currentIndex = _nearestRoutePointIndex(currentPosition);
    roadLoaded = isRoadLoadedForPhase(movementPhase);
  }

  double getDirectionAngle() {
    if (routePoints.length < 2) return 0;

    final nextIndex = (_currentIndex + 1).clamp(0, routePoints.length - 1);
    if (nextIndex == _currentIndex) return 0;

    final current = currentPosition;
    final next = routePoints[nextIndex];

    final deltaLng = next.longitude - current.longitude;
    final deltaLat = next.latitude - current.latitude;

    return atan2(deltaLng, deltaLat);
  }

  MonitoringBusModel copy() {
    return MonitoringBusModel._copy(
      busNumber: busNumber,
      routeNumber: routeNumber,
      routeName: routeName,
      category: category,
      color: color,
      isCircular: isCircular,
      garagePathPoints: List<LatLng>.from(garagePathPoints),
      outboundRoutePoints: List<LatLng>.from(outboundRoutePoints),
      inboundRoutePoints: List<LatLng>.from(inboundRoutePoints),
      routePoints: List<LatLng>.from(routePoints),
      garageStops: List<MonitoringStopModel>.from(garageStops),
      outboundStops: List<MonitoringStopModel>.from(outboundStops),
      inboundStops: List<MonitoringStopModel>.from(inboundStops),
      stops: List<MonitoringStopModel>.from(stops),
      currentPosition: currentPosition,
      movementPhase: movementPhase,
      currentIndex: _currentIndex,
      roadLoaded: roadLoaded,
      roadLoadedPhases: roadLoadedPhases,
    );
  }

  MonitoringBusModel copyForBus({
    required String busNumber,
    String? routeNumber,
    String? routeName,
    String? category,
    Color? color,
  }) {
    return MonitoringBusModel(
      busNumber: busNumber,
      routeNumber: routeNumber ?? this.routeNumber,
      routeName: routeName ?? this.routeName,
      category: category ?? this.category,
      color: color ?? this.color,
      routePoints: List<LatLng>.from(outboundRoutePoints),
      returnRoutePoints: List<LatLng>.from(inboundRoutePoints),
      garagePathPoints: List<LatLng>.from(garagePathPoints),
      stops: List<MonitoringStopModel>.from(outboundStops),
      returnStops: List<MonitoringStopModel>.from(inboundStops),
      isCircular: isCircular,
    );
  }
}
