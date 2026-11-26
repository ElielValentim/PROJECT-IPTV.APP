import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/constants.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';

void main() {
  group('WhatsApp', () {
    test('formata número brasileiro', () {
      expect(formatarWhatsapp('5591986161990'), '(91) 9 8616-1990');
      expect(formatarWhatsapp('91986161990'), '(91) 9 8616-1990');
    });
    test('gera link wa.me com DDI', () {
      expect(linkWhatsapp('(91) 9 8616-1990'), 'https://wa.me/5591986161990');
    });
  });

  group('Detecção de TV', () {
    DeviceProfile perfil(List<String> recursos, {String fab = 'x', String modelo = 'm'}) =>
        DeviceProfile.perfilAndroid(
          recursos: recursos,
          fabricante: fab,
          marca: 'marca',
          modelo: modelo,
          versaoApp: '1.0.0',
        );

    test('leanback = Android TV', () {
      final p = perfil(['android.software.leanback', 'android.hardware.touchscreen']);
      expect(p.isTv, isTrue);
      expect(p.plataforma, 'android_tv');
    });
    test('Fire TV pela Amazon', () {
      final p = perfil(['amazon.hardware.fire_tv'], fab: 'Amazon', modelo: 'AFTMM');
      expect(p.isTv, isTrue);
      expect(p.plataforma, 'fire_tv');
    });
    test('sem tela de toque = TV Box', () {
      final p = perfil(['android.hardware.wifi']);
      expect(p.isTv, isTrue);
      expect(p.plataforma, 'tv_box');
    });
    test('celular comum', () {
      final p = perfil(['android.hardware.touchscreen']);
      expect(p.isTv, isFalse);
      expect(p.plataforma, 'celular');
    });
  });
}
