// Renders the branding SVGs to PNG. Not part of the test suite.
// Runtime assets (bundled via `assets/branding/`) stay at the top level;
// platform-generator inputs go to export/ so they are not bundled.
// Run from the project root:
//   flutter test assets/branding/tools/render_test.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

const _dir = 'assets/branding';

/// (svg, output png, width, height, opaque)
const _jobs = <(String, String, int, int, bool)>[
  ('icon.svg', 'export/icon_1024.png', 1024, 1024, true),
  (
    'icon_adaptive_foreground.svg',
    'export/icon_adaptive_foreground.png',
    1024,
    1024,
    false,
  ),
  (
    'icon_adaptive_background.svg',
    'export/icon_adaptive_background.png',
    1024,
    1024,
    true,
  ),
  ('icon_monochrome.svg', 'export/icon_monochrome.png', 1024, 1024, false),
  ('splash_emblem.svg', 'splash_emblem.png', 480, 480, false),
  ('splash_android12.svg', 'export/splash_android12.png', 1152, 1152, false),
  ('splash_illustration.svg', 'splash_illustration.png', 360, 400, true),
  ('splash_illustration.svg', '2.0x/splash_illustration.png', 720, 800, true),
  ('splash_illustration.svg', '3.0x/splash_illustration.png', 1080, 1200, true),
  ('icon.svg', 'export/icon_48_preview.png', 48, 48, true),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('render branding', () async {
    final only = Platform.environment['ONLY'];
    for (final (src, out, w, h, opaque) in _jobs) {
      if (only != null && !src.contains(only)) continue;
      final svg = File('$_dir/$src').readAsStringSync();
      final info = await vg.loadPicture(SvgStringLoader(svg), null);
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      canvas.scale(w / info.size.width, h / info.size.height);
      canvas.drawPicture(info.picture);
      final img = await rec.endRecording().toImage(w, h);
      final raw = await img.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      final file = File('$_dir/$out')..parent.createSync(recursive: true);
      file.writeAsBytesSync(
        _encodePng(raw!.buffer.asUint8List(), w, h, opaque),
      );
      // ignore: avoid_print
      print('wrote $out ($w x $h, opaque=$opaque)');
    }
  });
}

Uint8List _encodePng(Uint8List rgba, int w, int h, bool opaque) {
  final ch = opaque ? 3 : 4;
  final rows = BytesBuilder();
  for (var y = 0; y < h; y++) {
    rows.addByte(0);
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      rows.add(rgba.sublist(i, i + ch));
    }
  }
  final out = BytesBuilder()..add([137, 80, 78, 71, 13, 10, 26, 10]);
  final ihdr = ByteData(13)
    ..setUint32(0, w)
    ..setUint32(4, h)
    ..setUint8(8, 8)
    ..setUint8(9, opaque ? 2 : 6);
  _chunk(out, 'IHDR', ihdr.buffer.asUint8List());
  _chunk(
    out,
    'IDAT',
    Uint8List.fromList(ZLibEncoder(level: 9).convert(rows.toBytes())),
  );
  _chunk(out, 'IEND', Uint8List(0));
  return out.toBytes();
}

void _chunk(BytesBuilder out, String type, Uint8List data) {
  final len = ByteData(4)..setUint32(0, data.length);
  out.add(len.buffer.asUint8List());
  final td = Uint8List.fromList([...type.codeUnits, ...data]);
  out.add(td);
  final crc = ByteData(4)..setUint32(0, _crc32(td));
  out.add(crc.buffer.asUint8List());
}

final _table = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
  }
  return c;
});

int _crc32(Uint8List bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _table[(c ^ b) & 0xFF] ^ (c >>> 8);
  }
  return c ^ 0xFFFFFFFF;
}
