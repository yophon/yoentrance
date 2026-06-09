import 'package:flutter_test/flutter_test.dart';
import 'package:yoentrance/main.dart';

void main() {
  test('defines the Yo Style entrance sites', () {
    expect(yoSites.map((site) => site.name), ['Show', 'Life', 'Board', 'Blog']);
    expect(yoSites.map((site) => site.url), [
      'https://979687.xyz/',
      'https://life.979687.xyz/',
      'https://board.979687.xyz/',
      'https://blog.979687.xyz/',
    ]);
  });
}
