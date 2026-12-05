import 'package:flutter_test/flutter_test.dart';
import 'package:hoc_trung_anh/gemini.dart';

void main() {
  test('parseJson bỏ được ```json', () {
    expect(Gemini.parseJson('```json\n{"a":1}\n```')['a'], 1);
  });
}
