import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

class MonitoringBusModel {
  final String busNumber;
  final String routeNumber;
  final String routeName;
  final String category;
  final Color color;
  final List<LatLng> routePoints;

  int currentPointIndex;
  double segmentProgress;
  bool isForward;

  final double speedMetersPerTick;

  MonitoringBusModel({
    required this.busNumber,
    required this.routeNumber,
    required this.routeName,
    required this.category,
    required this.color,
    required this.routePoints,
    this.currentPointIndex = 0,
    this.segmentProgress = 0,
    this.isForward = true,
    this.speedMetersPerTick = 2,
  });

  int get nextPointIndex {
    if (isForward) {
      return currentPointIndex >= routePoints.length - 1
          ? currentPointIndex - 1
          : currentPointIndex + 1;
    } else {
      return currentPointIndex <= 0
          ? currentPointIndex + 1
          : currentPointIndex - 1;
    }
  }

  LatLng get currentPosition {
    final start = routePoints[currentPointIndex];
    final end = routePoints[nextPointIndex];

    final lat =
        start.latitude + (end.latitude - start.latitude) * segmentProgress;
    final lng =
        start.longitude + (end.longitude - start.longitude) * segmentProgress;

    return LatLng(lat, lng);
  }

  void moveSmooth() {
    final start = routePoints[currentPointIndex];
    final end = routePoints[nextPointIndex];

    final distance = const Distance().as(
      LengthUnit.Meter,
      start,
      end,
    );

    if (distance == 0) return;

    segmentProgress += speedMetersPerTick / distance;

    if (segmentProgress >= 1) {
      currentPointIndex = nextPointIndex;
      segmentProgress = 0;

      if (currentPointIndex >= routePoints.length - 1) {
        isForward = false;
      }

      if (currentPointIndex <= 0) {
        isForward = true;
      }
    }
  }

  MonitoringBusModel copy() {
    return MonitoringBusModel(
      busNumber: busNumber,
      routeNumber: routeNumber,
      routeName: routeName,
      category: category,
      color: color,
      routePoints: routePoints,
      currentPointIndex: currentPointIndex,
      segmentProgress: segmentProgress,
      isForward: isForward,
      speedMetersPerTick: speedMetersPerTick,
    );
  }
}