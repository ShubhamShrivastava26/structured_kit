import 'dart:convert';

final _plainKey = RegExp(r'^[A-Za-z_$][\w$]*$');

/// How [key] looks in a path: `.title`, or `["my title"]` if it is unusual.
String keySegment(String key) =>
    _plainKey.hasMatch(key) ? '.$key' : '[${jsonEncode(key)}]';
