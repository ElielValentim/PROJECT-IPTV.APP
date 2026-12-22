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

  group('Windows', () {
    test('modo TV, fabricante e modelo do BIOS, sem nome do computador', () {
      final p = DeviceProfile.perfilWindows(fabricante: ' SAMSUNG ELECTRONICS CO., LTD. ', modelo: '550XDA', versaoApp: '1.0.10');
      expect(p.isTv, isTrue);
      expect(p.plataforma, 'windows');
      expect(p.marca, 'SAMSUNG ELECTRONICS CO., LTD.');
      expect(p.modelo, '550XDA');
      expect(p.nomeSugerido, 'Computador');
    });
    test('BIOS vazio ou com texto padrão vira PC / Computador', () {
      final p = DeviceProfile.perfilWindows(fabricante: 'To be filled by O.E.M.', modelo: 'System Product Name', versaoApp: '1');
      expect(p.marca, 'PC');
      expect(p.modelo, 'Computador');
      final n = DeviceProfile.perfilWindows(versaoApp: '1');
      expect(n.isTv, isTrue);
      expect(n.marca, 'PC');
    });
    test('versão do Windows: build decide entre 10 e 11 e cabe nos 20 caracteres do painel', () {
      String v(String produto, String exibida, int build) {
        final t = DeviceProfile.versaoWindows(produto: produto, versaoExibida: exibida, build: build);
        expect(t.length, lessThanOrEqualTo(20), reason: t);
        return t;
      }

      expect(v('Windows 10 Home Single Language', '25H2', 26300), 'Win 11 25H2 (26300)');
      expect(v('Windows 10 Pro', '22H2', 19045), 'Win 10 22H2 (19045)');
      expect(v('Windows Server 2022 Standard', '21H2', 20348), 'Win 21H2 (20348)');
      expect(v('', '', 1), 'Win (1)');
      v('Windows 10 Pro', 'versão inesperada', 26300);
    });
  });
}
