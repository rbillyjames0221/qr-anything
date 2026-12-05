import 'package:flutter_test/flutter_test.dart';
import 'package:qr_anything/payloads.dart';
void main(){
  test('GTIN',(){expect(checkDigit('400638133393'),'1');expect(validGtin('4006381333931'),true);expect(validGtin('4006381333932'),false);});
  test('Wi-Fi escaping',(){expect(buildPayload('Wi-Fi',{'SSID':'a;b','Password':'c:d','Security':'WPA'}),r'WIFI:T:WPA;S:a\;b;P:c\:d;H:false;;');});
  test('sensitive classification',(){expect(sensitive('otpauth://totp/a?secret=ABC'),true);expect(sensitive('WIFI:T:WPA;S:X;P:Y;;'),true);});
  test('unsafe website rejected',(){expect(()=>buildPayload('Website',{'URL':'javascript:alert(1)'}),throwsFormatException);});
  test('coordinates',(){expect(()=>buildPayload('Location',{'Latitude':'91','Longitude':'0'}),throwsFormatException);});
  test('payment preserved',(){expect(buildPayload('Payment (original)',{'Original provider payload':' 000201ABC '}),' 000201ABC ');});
  test('CRC check vector',(){expect(crc16('123456789'),0x29b1);});
  test('malformed payment',(){expect(()=>inspectEmv('000299'),throwsFormatException);});
}
