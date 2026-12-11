import 'package:finarc/core/database/backup/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BackupService.csvCell', () {
    test('defuses formula-leading text', () {
      expect(BackupService.csvCell('=HYPERLINK("x")'), '"\'=HYPERLINK(""x"")"');
      expect(BackupService.csvCell('+cmd'), "'+cmd");
      expect(BackupService.csvCell('@SUM(A1)'), "'@SUM(A1)");
      expect(BackupService.csvCell('-1+1'), "'-1+1");
      expect(BackupService.csvCell('\tfoo'), "'\tfoo");
    });

    test('leaves numbers and normal text alone', () {
      expect(BackupService.csvCell(-250.5), '-250.5');
      expect(BackupService.csvCell(42), '42');
      expect(BackupService.csvCell('-250.50'), '-250.50');
      expect(BackupService.csvCell('Swiggy'), 'Swiggy');
      expect(BackupService.csvCell(null), '');
      expect(BackupService.csvCell(true), 'true');
    });

    test('still quotes commas, quotes and newlines', () {
      expect(BackupService.csvCell('a,b'), '"a,b"');
      expect(BackupService.csvCell('say "hi"'), '"say ""hi"""');
      expect(BackupService.csvCell('a\nb'), '"a\nb"');
    });
  });
}
