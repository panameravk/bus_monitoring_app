import 'dart:math';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'monitoring_stop_model.dart';

class MonitoringBusModel {
  final String busNumber;
  final String routeNumber;
  final String routeName;
  final String category;
  final Color color;
  final String technicalStatus;

  /// false — прямое направление, true — обратное направление.
  final bool isReturnDirection;

  List<LatLng> routePoints;
  final List<MonitoringStopModel> stops;
  LatLng currentPosition;

  int _currentIndex = 0;
  DateTime _lastMoveTime = DateTime.now();

  static const double _speedMetersPerSecond = 12.0;

  bool roadLoaded;

  MonitoringBusModel({
    required this.busNumber,
    required this.routeNumber,
    required this.routeName,
    required this.category,
    required this.color,
    required this.technicalStatus,
    required List<LatLng> routePoints,
    List<MonitoringStopModel>? stops,
    this.isReturnDirection = false,
    this.roadLoaded = false,
  })  : routePoints = isReturnDirection
      ? List<LatLng>.from(routePoints.reversed)
      : List<LatLng>.from(routePoints),
        stops = _prepareStops(
          routeNumber: routeNumber,
          routeName: routeName,
          routePoints: routePoints,
          suppliedStops: stops,
          isReturnDirection: isReturnDirection,
        ),
        currentPosition = isReturnDirection ? routePoints.last : routePoints.first;

  MonitoringBusModel._copy({
    required this.busNumber,
    required this.routeNumber,
    required this.routeName,
    required this.category,
    required this.color,
    required this.technicalStatus,
    required this.isReturnDirection,
    required this.routePoints,
    required this.stops,
    required this.currentPosition,
    required int currentIndex,
    required this.roadLoaded,
  }) : _currentIndex = currentIndex;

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
      'Средний проспект В.О.',
      '8-я линия В.О.',
      'Петроградская сторона',
      'Каменноостровский проспект',
      'Чёрная речка',
      'Новосибирская ул.',
    ],
    '9': [
      'Автобусный парк №2',
      'Вербная улица',
      'Репищева улица',
      'Парашютная улица',
      'Афонская улица',
      'Комендантский проспект',
      'Площадь Комендантская',
      'Серебристый бульвар',
      'Парашютная улица',
      'Репищева улица',
      'Вербная улица',
      'Макулатурный проезд',
      'Проспект Тореза',
      'Светлановский проспект',
      'Политехническая улица',
      'Площадь Мужества',
    ],
    '19': [
      'Платформа Новая Деревня',
      'Торфяная дорога',
      'Богатырский проспект',
      'Коломяжский проспект',
      'Станция метро «Пионерская»',
      'Чёрная речка',
      'Савушкина улица',
      'Платформа Новая Деревня',
    ],
    '40': [
      'Автобусный парк №2',
      'Вербная улица',
      'Репищева улица',
      'Афонская улица',
      'Парашютная улица',
      'Богатырский проспект',
      'Коломяжский проспект',
      'Станция метро «Пионерская»',
      'Проспект Испытателей',
      'Площадь Мужества',
      'Светлановский проспект',
      'Проспект Науки',
      'Гражданский проспект',
      'Суздальский проспект',
      'Проспект Просвещения',
      'Станция метро «Гражданский проспект»',
      'Учительская улица',
      'Проспект Культуры',
    ],
    '76': [
      'Площадь Восстания',
      'Невский проспект',
      'Литейный проспект',
      'Финляндский вокзал',
      'Петроградская сторона',
      'Чёрная речка',
      'Старая Деревня',
      'Рабочий посёлок',
    ],
    '86': [
      'Улица Жени Егоровой',
      'Проспект Просвещения',
      'Проспект Художников',
      'Проспект Науки',
      'Светлановский проспект',
      'Площадь Мужества',
    ],
    '93': [
      'Лахтинский разлив',
      'Лахтинский проспект',
      'Старая Деревня',
      'Богатырский проспект',
      'Комендантский проспект',
      'Светлановская площадь',
      'Проспект Просвещения',
      'Проспект Культуры',
    ],
    '123': [
      'Улица Жени Егоровой',
      'Проспект Просвещения',
      'Светлановский проспект',
      'Проспект Науки',
      'Гражданский проспект',
      'Проспект Косыгина',
      'Станция метро «Ладожская»',
    ],
    '127': [
      'Автобусный парк №2',
      'Вербная улица',
      'Репищева улица',
      'Коломяжский проспект',
      'Пионерская',
      'Богатырский проспект',
      'Комендантский проспект',
      'Долгоозёрная улица',
      'Шуваловский проспект',
      'Парашютная улица',
      'Плесецкая улица',
      'Комендантский проспект',
      'Глухарская улица',
      'Арцеуловская аллея',
    ],
    '128': [
      'Наличная ул.',
      'Большой проспект В.О.',
      'Средний проспект В.О.',
      'Тучков мост',
      'Петроградская сторона',
      'Каменноостровский проспект',
      'Аптекарский остров',
    ],
    '134': [
      'Лахтинский разлив',
      'Лахтинский проспект',
      'Старая Деревня',
      'Комендантский проспект',
      'Богатырский проспект',
      'Парашютная улица',
      'Улица Щербакова',
    ],
    '143': [
      'Улица Жени Егоровой',
      'Проспект Просвещения',
      'Проспект Художников',
      'Светлановский проспект',
      'Проспект Науки',
      'Политехническая улица',
      'Станция метро «Политехническая»',
    ],
    '154': [
      'Станция метро «Старая Деревня»',
      'Торфяная дорога',
      'Богатырский проспект',
      'Комендантский проспект',
      'Парашютная улица',
      'Шуваловский проспект',
    ],
    '171': [
      'Улица Жени Егоровой',
      'Проспект Просвещения',
      'Светлановский проспект',
      'Площадь Мужества',
      'Лесной проспект',
      'Кантемировская улица',
      'АО «Климов»',
    ],
    '172': [
      'Репищева улица',
      'Вербная улица',
      'Парашютная улица',
      'Долгоозёрная улица',
      'Комендантская площадь',
      'Станция метро «Комендантский проспект»',
    ],
    '180': [
      'Улица Жени Егоровой',
      'Проспект Просвещения',
      'Шуваловский проспект',
      'Парашютная улица',
      'Каменка',
      'Посёлок Каменка',
    ],
    '184': [
      'Улица Шаврова',
      'Комендантский проспект',
      'Долгоозёрная улица',
      'Парашютная улица',
      'Проспект Просвещения',
      'Улица Жени Егоровой',
    ],
    '198': [
      'Улица Жени Егоровой',
      'Проспект Просвещения',
      'Проспект Энгельса',
      'Парнас',
      'Станция метро «Парнас»',
      'Парнас',
    ],
    '221': [
      'Станция метро «Пионерская»',
      'Коломяжский проспект',
      'Удельная',
      'Проспект Энгельса',
      'Парголово',
      'Северное кладбище',
    ],
    '397': [
      'Станция метро «Проспект Просвещения»',
      'Проспект Энгельса',
      'Парнас',
      'Посёлок Парголово',
      'СПК «Пригородный»',
    ],
    '398': [
      'Станция Парголово',
      'Парголово',
      'Левашово',
      'Песочный',
      'Платформа Песочная',
    ],
    '1Мб': [
      'Проспект Маршала Жукова',
      'Автово',
      'Балтийская',
      'Площадь Восстания',
      'Чернышевская',
    ],
    '2Мб': [
      'Улица Жени Егоровой',
      'Озерки',
      'Петроградская',
      'Невский проспект',
      'Технологический институт',
      'Новокузнецкая улица',
    ],
    '5М': [
      'Проспект Просвещения',
      'Площадь Мужества',
      'Площадь Восстания',
      'Лиговский проспект',
      'Ночной маршрут линии М5',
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
        final safeIndex = index.clamp(0, routeStopNames.length - 1);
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

  /// Автобус двигается, если он не находится в состоянии серьёзного повреждения.
  bool get canMove => technicalStatus != 'Поврежден, ждёт мастеров';

  /// Автобус двигается, но требует внимания ремонтной службы.
  bool get hasRepairRequest => technicalStatus == 'В заявке на ремонт';

  /// Текст направления для карточки.
  String get directionTitle =>
      isReturnDirection ? 'Обратное направление' : 'Прямое направление';

  /// Текст с последней остановкой или местом простоя для карточки.
  String get locationDescription {
    if (stops.isEmpty) {
      return canMove ? 'Последняя остановка: не определена' : 'Место простоя: не определено';
    }

    if (!canMove) {
      final segment = _getCurrentStopSegment();
      if (segment == null) {
        return 'Стоит у остановки: ${stops.first.name}';
      }

      return 'Стоит между: ${segment.$1.name} — ${segment.$2.name}';
    }

    return 'Последняя остановка: $lastPassedStopName';
  }

  /// Последняя остановка, которую автобус уже проехал.
  String get lastPassedStopName {
    if (stops.isEmpty) return 'не определена';

    final currentRouteIndex = _currentIndex.clamp(0, routePoints.length - 1);
    int lastStopIndex = 0;

    for (int i = 0; i < stops.length; i++) {
      final stopRouteIndex = _nearestRoutePointIndex(stops[i].position);

      if (stopRouteIndex <= currentRouteIndex) {
        lastStopIndex = i;
      } else {
        break;
      }
    }

    return stops[lastStopIndex].name;
  }

  (MonitoringStopModel, MonitoringStopModel)? _getCurrentStopSegment() {
    if (stops.length < 2) return null;

    final currentRouteIndex = _currentIndex.clamp(0, routePoints.length - 1);

    MonitoringStopModel previousStop = stops.first;
    MonitoringStopModel nextStop = stops[1];

    for (int i = 0; i < stops.length; i++) {
      final stopRouteIndex = _nearestRoutePointIndex(stops[i].position);

      if (stopRouteIndex <= currentRouteIndex) {
        previousStop = stops[i];

        if (i + 1 < stops.length) {
          nextStop = stops[i + 1];
        }
      } else {
        nextStop = stops[i];
        break;
      }
    }

    if (previousStop.name == nextStop.name && stops.length > 1) {
      nextStop = stops[1];
    }

    return (previousStop, nextStop);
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

  /// Обновляет позицию, полученную от водителя через Firestore.
  void updateExternalPosition(LatLng position) {
    currentPosition = position;
    _currentIndex = _nearestRoutePointIndex(position);
    _lastMoveTime = DateTime.now();
  }

  /// Заменяет упрощённые точки маршрута на детальную линию по дорогам.
  void updateRoutePoints(List<LatLng> newPoints) {
    if (newPoints.isEmpty) return;

    routePoints = newPoints;
    _currentIndex = 0;
    currentPosition = routePoints.first;
    _lastMoveTime = DateTime.now();
  }

  /// Плавное движение по маршруту с учётом расстояния между точками.
  void moveSmooth() {
    if (!canMove) return;
    if (routePoints.length < 2) return;

    final now = DateTime.now();
    final deltaSeconds = now.difference(_lastMoveTime).inMilliseconds / 1000;
    _lastMoveTime = now;

    double distanceToMove = _speedMetersPerSecond * deltaSeconds;
    final distance = const Distance();

    while (distanceToMove > 0 && routePoints.length > 1) {
      if (_currentIndex >= routePoints.length - 1) {
        _currentIndex = 0;
        currentPosition = routePoints.first;
        return;
      }

      final target = routePoints[_currentIndex + 1];

      final segmentDistance = distance.as(
        LengthUnit.Meter,
        currentPosition,
        target,
      );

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

  /// Угол поворота иконки выбранного автобуса.
  double getDirectionAngle() {
    if (routePoints.length < 2) return 0;

    final nextIndex = _currentIndex + 1;
    if (nextIndex >= routePoints.length) return 0;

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
      technicalStatus: technicalStatus,
      isReturnDirection: isReturnDirection,
      routePoints: List<LatLng>.from(routePoints),
      stops: List<MonitoringStopModel>.from(stops),
      currentPosition: currentPosition,
      currentIndex: _currentIndex,
      roadLoaded: roadLoaded,
    );
  }
}
