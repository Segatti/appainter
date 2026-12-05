import 'package:appainter/embedded_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const editorOrigin = 'https://editor.example';

  test('uses the editor origin when the host omits parentOrigin', () {
    expect(
      resolveEmbeddedParentOrigin(
        editorOrigin: editorOrigin,
        requestedOrigin: null,
        allowedOrigins: '',
      ),
      editorOrigin,
    );
  });

  test('accepts only an explicitly allowed full parent origin', () {
    const host = 'https://host.example:8443';
    String? resolve(String origin) => resolveEmbeddedParentOrigin(
          editorOrigin: editorOrigin,
          requestedOrigin: origin,
          allowedOrigins: 'https://other.example, $host',
        );

    expect(resolve(host), host);
    expect(resolve('https://host.example'), isNull);
    expect(resolve('$host/path'), isNull);
    expect(resolve('null'), isNull);
  });
}
