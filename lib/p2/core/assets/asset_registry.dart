
// lib/core/assets/asset_registry.dart

import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

class AssetRegistry {
  static const _icons = <String, IconData>{
    'vehicle_2w': Icons.two_wheeler,
    'vehicle_3w': Icons.electric_rickshaw,
    'vehicle_4w': Icons.directions_car,
    'vehicle_van': Icons.airport_shuttle,
    'vehicle_truck': Icons.local_shipping,
    'vehicle_bus': Icons.directions_bus,
  };

  static const _files = <String, String>{
    'vehicle_2w': 'vehicle_2w.png',
    'vehicle_3w': 'vehicle_3w.png',
    'vehicle_4w': 'vehicle_4w.png',
    'vehicle_van': 'vehicle_van.png',
    'vehicle_truck': 'vehicle_truck.png',
    'vehicle_bus': 'vehicle_bus.png',
  };

  static String path(String key) {
    return 'assets/images/${_files[key] ?? '$key.png'}';
  }

  static Widget image(
      String key, {
        double? height,
        double? width,
        BoxFit fit = BoxFit.contain,
      }) {
    return Image.asset(
      path(key),
      height: height,
      width: width,
      fit: fit,
      errorBuilder: (context, error, stackTrace) {
        return SizedBox(
          height: height,
          width: width,
          child: Center(
            child: Icon(
              _icons[key] ?? Icons.image_outlined,
              color: PbColors.muted,
              size: 40,
            ),
          ),
        );
      },
    );
  }
}
