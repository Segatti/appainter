import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:json_theme/json_theme.dart';
import 'package:web/web.dart' as web;

import 'analytics/analytics.dart';
import 'app.dart';
import 'embedded_config.dart';
import 'font/font.dart';
import 'home/home.dart';

@JS('Object.is')
external bool _sameWindow(JSAny? first, JSAny? second);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final parent = web.window.parent;
  final params = Uri.base.queryParameters;
  final channel = params['channel'];
  final parentOrigin = resolveEmbeddedParentOrigin(
    editorOrigin: web.window.location.origin,
    requestedOrigin: params['parentOrigin'],
    allowedOrigins: const String.fromEnvironment(
      'APPAINTER_ALLOWED_PARENT_ORIGINS',
    ),
  );
  if (parent == null ||
      _sameWindow(parent, web.window) ||
      channel == null ||
      channel.isEmpty ||
      parentOrigin == null) {
    _showLoadError();
    return;
  }

  final bridge = _EmbeddedBridge(parent, channel, parentOrigin);
  try {
    final data = await bridge.connect();
    embeddedLanguage = normalizeEmbeddedLanguage(data['language'] as String?);
    embeddedSaveLabel = data['saveLabel'] as String?;
    final brightness = Brightness.values.byName(data['variant'] as String);
    final encodedTheme = data['themeJson'] as String?;
    final json = encodedTheme == null
        ? null
        : jsonDecode(encodedTheme) as Map<String, dynamic>;
    final theme = json == null
        ? ThemeData(brightness: brightness)
        : ThemeDecoder.decodeThemeData(json, validate: false);
    if (theme == null || theme.brightness != brightness) {
      throw const FormatException('Invalid initial theme.');
    }
    final family = json?['appainterFontFamily'] ?? json?['bewFontFamily'];
    runApp(
      MyApp(
        initialTheme: theme,
        initialFontFamily:
            family is String && GoogleFonts.asMap().containsKey(family)
                ? family
                : null,
        homeRepo: _EmbeddedHomeRepository(bridge, brightness),
        fontRepo: FontRepository(),
        analyticsRepo: EmptyAnalyticsRepository(),
      ),
    );
  } catch (_) {
    _showLoadError();
  }
}

void _showLoadError() {
  runApp(
    MaterialApp(
      home: Scaffold(body: Center(child: Text(embeddedLabel('loadError')))),
    ),
  );
}

class _EmbeddedHomeRepository extends HomeRepository {
  _EmbeddedHomeRepository(this._bridge, this._brightness);

  final _EmbeddedBridge _bridge;
  final Brightness _brightness;

  @override
  Future<bool> getIsDarkTheme() async => _brightness == Brightness.dark;

  @override
  Future<bool> exportTheme(ThemeData theme) async {
    try {
      final json = ThemeEncoder.encodeThemeData(theme);
      if (json == null) return false;
      final family =
          theme.textTheme.bodyMedium?.fontFamilyFallback?.firstOrNull;
      if (family != null && GoogleFonts.asMap().containsKey(family)) {
        json['appainterFontFamily'] = family;
      }
      return await _bridge.save(jsonEncode(json));
    } catch (_) {
      return false;
    }
  }
}

class _EmbeddedBridge {
  _EmbeddedBridge(this._parent, this._channel, this._origin);

  static const _protocol = 'appainter.embed.v1';
  final web.Window _parent;
  final String _channel;
  final String _origin;
  final _init = Completer<Map<String, dynamic>>();
  Completer<bool>? _save;

  Future<Map<String, dynamic>> connect() async {
    web.window.addEventListener('message', _onMessage.toJS);
    _send('ready');
    final retry = Timer.periodic(const Duration(milliseconds: 500), (_) {
      _send('ready');
    });
    try {
      return await _init.future.timeout(const Duration(seconds: 40));
    } finally {
      retry.cancel();
    }
  }

  Future<bool> save(String json) async {
    final pending = Completer<bool>();
    _save = pending;
    try {
      _send('save', json);
      return await pending.future;
    } finally {
      _save = null;
    }
  }

  void _onMessage(web.MessageEvent event) {
    final raw = event.data;
    if (event.origin != _origin ||
        !_sameWindow(event.source, _parent) ||
        raw == null ||
        !raw.isA<JSString>()) {
      return;
    }
    final data = (raw as JSString).toDart;
    if (data.length > 1024 * 1024) return;
    final Object? message;
    try {
      message = jsonDecode(data);
    } on FormatException {
      return;
    }
    if (message is! Map ||
        message['protocol'] != _protocol ||
        message['channel'] != _channel) {
      return;
    }

    if (message['type'] == 'init' && !_init.isCompleted) {
      final payload = message['payload'];
      if (payload is Map<String, dynamic>) _init.complete(payload);
    } else if (message['type'] == 'saveResult') {
      final save = _save;
      if (save != null && !save.isCompleted) {
        save.complete(message['payload'] == true);
      }
    }
  }

  void _send(String type, [Object? payload]) {
    _parent.postMessage(
      jsonEncode({
        'protocol': _protocol,
        'channel': _channel,
        'type': type,
        'payload': payload,
      }).toJS,
      _origin.toJS,
    );
  }
}
