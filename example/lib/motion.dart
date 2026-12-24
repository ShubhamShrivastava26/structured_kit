import 'package:flutter/widgets.dart';

/// [duration], or none if the person asked for less movement.
///
/// iOS reports this as reduced motion, and Android as disabled animations.
Duration motion(BuildContext context, Duration duration) =>
    MediaQuery.reduceMotionOf(context) ||
        MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : duration;
