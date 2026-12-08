import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Avisos curtos vindos de fora das telas (ex.: "Lista atualizada" depois de
/// uma atualização em segundo plano). O app mostra cada um com o `VnToast`.
final avisoGlobalProvider = Provider<StreamController<String>>((ref) {
  final c = StreamController<String>.broadcast();
  ref.onDispose(c.close);
  return c;
});

extension AvisoGlobal on Ref {
  void avisar(String texto) {
    final c = read(avisoGlobalProvider);
    if (!c.isClosed) c.add(texto);
  }
}
