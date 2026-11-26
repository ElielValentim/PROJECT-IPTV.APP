import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';

/// Número de WhatsApp de suporte (será lido de `config_app` na etapa 2).
final whatsappSuporteProvider = Provider<String>(
  (ref) => AppConst.whatsappPadrao,
);
