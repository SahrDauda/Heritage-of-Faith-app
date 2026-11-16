import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum BrandIconType {
  home,
  messages,
  read,
  connect,
  more,
  skipBack15,
  skipForward15,
  centrePin,
  give,
  salvation,
}

class BrandIcon extends StatelessWidget {
  final BrandIconType icon;
  final bool isFilled;
  final double size;
  final Color? color;
  final String? semanticLabel;

  const BrandIcon({
    super.key,
    required this.icon,
    this.isFilled = false,
    this.size = 24.0,
    this.color,
    this.semanticLabel,
  });

  String get _assetPath {
    switch (icon) {
      case BrandIconType.home:
        return isFilled ? 'assets/icons/home_filled.svg' : 'assets/icons/home_outline.svg';
      case BrandIconType.messages:
        return isFilled ? 'assets/icons/messages_filled.svg' : 'assets/icons/messages_outline.svg';
      case BrandIconType.read:
        return isFilled ? 'assets/icons/read_filled.svg' : 'assets/icons/read_outline.svg';
      case BrandIconType.connect:
        return isFilled ? 'assets/icons/connect_filled.svg' : 'assets/icons/connect_outline.svg';
      case BrandIconType.more:
        return isFilled ? 'assets/icons/more_filled.svg' : 'assets/icons/more_outline.svg';
      case BrandIconType.skipBack15:
        return 'assets/icons/skip_back_15.svg';
      case BrandIconType.skipForward15:
        return 'assets/icons/skip_forward_15.svg';
      case BrandIconType.centrePin:
        return isFilled ? 'assets/icons/centre_pin_filled.svg' : 'assets/icons/centre_pin_outline.svg';
      case BrandIconType.give:
        return isFilled ? 'assets/icons/give_filled.svg' : 'assets/icons/give_outline.svg';
      case BrandIconType.salvation:
        return isFilled ? 'assets/icons/salvation_filled.svg' : 'assets/icons/salvation_outline.svg';
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface;

    return Semantics(
      label: semanticLabel,
      child: SvgPicture.asset(
        _assetPath,
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(effectiveColor, BlendMode.srcIn),
      ),
    );
  }
}

