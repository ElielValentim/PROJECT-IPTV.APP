import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('pt')];

  /// No description provided for @appTitle.
  ///
  /// In pt, this message translates to:
  /// **'VNEXUS TV'**
  String get appTitle;

  /// No description provided for @navInicio.
  ///
  /// In pt, this message translates to:
  /// **'Início'**
  String get navInicio;

  /// No description provided for @navAoVivo.
  ///
  /// In pt, this message translates to:
  /// **'TV ao vivo'**
  String get navAoVivo;

  /// No description provided for @navAoVivoCurto.
  ///
  /// In pt, this message translates to:
  /// **'Ao vivo'**
  String get navAoVivoCurto;

  /// No description provided for @navFilmes.
  ///
  /// In pt, this message translates to:
  /// **'Filmes'**
  String get navFilmes;

  /// No description provided for @navSeries.
  ///
  /// In pt, this message translates to:
  /// **'Séries'**
  String get navSeries;

  /// No description provided for @navGuia.
  ///
  /// In pt, this message translates to:
  /// **'Guia'**
  String get navGuia;

  /// No description provided for @navBusca.
  ///
  /// In pt, this message translates to:
  /// **'Busca'**
  String get navBusca;

  /// No description provided for @navConfiguracoes.
  ///
  /// In pt, this message translates to:
  /// **'Configurações'**
  String get navConfiguracoes;

  /// No description provided for @navMais.
  ///
  /// In pt, this message translates to:
  /// **'Mais'**
  String get navMais;

  /// No description provided for @acaoTentarNovamente.
  ///
  /// In pt, this message translates to:
  /// **'Tentar novamente'**
  String get acaoTentarNovamente;

  /// No description provided for @acaoCancelar.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get acaoCancelar;

  /// No description provided for @acaoSalvar.
  ///
  /// In pt, this message translates to:
  /// **'Salvar'**
  String get acaoSalvar;

  /// No description provided for @acaoSair.
  ///
  /// In pt, this message translates to:
  /// **'Sair'**
  String get acaoSair;

  /// No description provided for @acaoEntrar.
  ///
  /// In pt, this message translates to:
  /// **'Entrar'**
  String get acaoEntrar;

  /// No description provided for @acaoCriarConta.
  ///
  /// In pt, this message translates to:
  /// **'Criar conta'**
  String get acaoCriarConta;

  /// No description provided for @acaoAssistir.
  ///
  /// In pt, this message translates to:
  /// **'Assistir'**
  String get acaoAssistir;

  /// No description provided for @acaoContinuar.
  ///
  /// In pt, this message translates to:
  /// **'Continuar'**
  String get acaoContinuar;

  /// No description provided for @acaoFavoritar.
  ///
  /// In pt, this message translates to:
  /// **'Favoritar'**
  String get acaoFavoritar;

  /// No description provided for @acaoRemoverFavorito.
  ///
  /// In pt, this message translates to:
  /// **'Remover dos favoritos'**
  String get acaoRemoverFavorito;

  /// No description provided for @sairDoAppTitulo.
  ///
  /// In pt, this message translates to:
  /// **'Sair do VNEXUS TV?'**
  String get sairDoAppTitulo;

  /// No description provided for @sairDoAppMensagem.
  ///
  /// In pt, this message translates to:
  /// **'Deseja fechar o aplicativo?'**
  String get sairDoAppMensagem;

  /// No description provided for @carregando.
  ///
  /// In pt, this message translates to:
  /// **'Carregando…'**
  String get carregando;

  /// No description provided for @emBreve.
  ///
  /// In pt, this message translates to:
  /// **'Em breve'**
  String get emBreve;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
