import 'package:flutter/material.dart';

IconData categoryIcon(String name) {
  switch (name) {
    case 'shopping_basket':
      return Icons.shopping_basket_outlined;
    case 'shopping_bag':
      return Icons.shopping_bag_outlined;
    case 'restaurant':
      return Icons.restaurant_outlined;
    case 'card_giftcard':
      return Icons.card_giftcard_outlined;
    case 'local_gas_station':
      return Icons.local_gas_station_outlined;
    case 'handyman':
      return Icons.handyman_outlined;
    case 'directions_car':
      return Icons.directions_car_outlined;
    case 'build':
      return Icons.build_outlined;
    case 'bolt':
      return Icons.bolt_outlined;
    case 'favorite':
      return Icons.favorite_outline;
    case 'movie':
      return Icons.movie_outlined;
    case 'flight':
      return Icons.flight_outlined;
    case 'school':
      return Icons.school_outlined;
    case 'spa':
      return Icons.spa_outlined;
    case 'label':
      return Icons.label_outline;
    default:
      return Icons.more_horiz;
  }
}

Color parseHex(String hex) {
  final value = hex.replaceAll('#', '');
  return Color(int.parse('FF$value', radix: 16));
}
