const isEmbedded = bool.fromEnvironment('APPAINTER_EMBEDDED');

String embeddedLanguage = 'en';
String? embeddedSaveLabel;

String normalizeEmbeddedLanguage(String? raw) {
  if (raw == null || raw.isEmpty) return 'en';
  final code = raw.split('_').first.split('-').first.toLowerCase();
  return switch (code) {
    'pt' => 'pt',
    'es' => 'es',
    _ => 'en',
  };
}

const _labels = {
  'pt': {
    'save': 'Salvar tema',
    'saved': 'Tema salvo.',
    'saveError': 'Não foi possível salvar o tema. Tente novamente.',
    'loadError': 'Não foi possível abrir o tema no Appainter.',
  },
  'en': {
    'save': 'Save theme',
    'saved': 'Theme saved.',
    'saveError': 'Could not save the theme. Try again.',
    'loadError': 'Could not open the theme in Appainter.',
  },
  'es': {
    'save': 'Guardar tema',
    'saved': 'El tema se guardó.',
    'saveError': 'No se pudo guardar el tema. Inténtalo de nuevo.',
    'loadError': 'No se pudo abrir el tema en Appainter.',
  },
};

String embeddedLabel(String key) {
  if (key == 'save' && embeddedSaveLabel != null) return embeddedSaveLabel!;
  return (_labels[embeddedLanguage] ?? _labels['en'])![key]!;
}

String? resolveEmbeddedParentOrigin({
  required String editorOrigin,
  required String? requestedOrigin,
  required String allowedOrigins,
}) {
  if (requestedOrigin == null || requestedOrigin == editorOrigin) {
    return editorOrigin;
  }
  final uri = Uri.tryParse(requestedOrigin);
  if (uri == null ||
      (!uri.isScheme('http') && !uri.isScheme('https')) ||
      uri.host.isEmpty ||
      uri.origin != requestedOrigin) {
    return null;
  }
  return allowedOrigins
          .split(',')
          .map((origin) => origin.trim())
          .contains(requestedOrigin)
      ? requestedOrigin
      : null;
}
