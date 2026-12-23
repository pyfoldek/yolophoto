import "dart:typed_data";

import "package:flutter_test/flutter_test.dart";
import "package:photos/yolo/color_index.dart";

void main() {
  test("every swatch is recognised as its own colour", () {
    for (final color in PhotoColor.values) {
      final value = color.swatch.toARGB32();
      expect(
        classifyColor(value >> 16 & 255, value >> 8 & 255, value & 255),
        color,
      );
    }
  });

  test("shares follow the area of each colour", () {
    final pixels = Uint8List.fromList([
      for (var i = 0; i < 3; i++) ...[62, 99, 221, 255],
      229, 72, 77, 255, //
    ]);
    final shares = colorShares(pixels);
    expect(shares[PhotoColor.blue.index], 191);
    expect(shares[PhotoColor.red.index], 63);
    expect(shares[PhotoColor.green.index], 0);
  });
}
