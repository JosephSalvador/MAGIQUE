import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_sw.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of MagiqueL10n
/// returned by `MagiqueL10n.of(context)`.
///
/// Applications need to include `MagiqueL10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: MagiqueL10n.localizationsDelegates,
///   supportedLocales: MagiqueL10n.supportedLocales,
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
/// be consistent with the languages listed in the MagiqueL10n.supportedLocales
/// property.
abstract class MagiqueL10n {
  MagiqueL10n(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static MagiqueL10n? of(BuildContext context) {
    return Localizations.of<MagiqueL10n>(context, MagiqueL10n);
  }

  static const LocalizationsDelegate<MagiqueL10n> delegate =
      _MagiqueL10nDelegate();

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
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('sw')
  ];

  /// No description provided for @appTitle.
  ///
  /// In sw, this message translates to:
  /// **'Magique Business OS'**
  String get appTitle;

  /// No description provided for @posAppTitle.
  ///
  /// In sw, this message translates to:
  /// **'Magique POS'**
  String get posAppTitle;

  /// No description provided for @portalAppTitle.
  ///
  /// In sw, this message translates to:
  /// **'Tovuti ya Magique'**
  String get portalAppTitle;

  /// No description provided for @opsAppTitle.
  ///
  /// In sw, this message translates to:
  /// **'Magique Ops'**
  String get opsAppTitle;

  /// No description provided for @clientAppTitle.
  ///
  /// In sw, this message translates to:
  /// **'Magique Mteja'**
  String get clientAppTitle;

  /// No description provided for @dashboard.
  ///
  /// In sw, this message translates to:
  /// **'Dashibodi'**
  String get dashboard;

  /// No description provided for @overview.
  ///
  /// In sw, this message translates to:
  /// **'Muhtasari'**
  String get overview;

  /// No description provided for @operations.
  ///
  /// In sw, this message translates to:
  /// **'Operesheni'**
  String get operations;

  /// No description provided for @barAndKitchen.
  ///
  /// In sw, this message translates to:
  /// **'Ukarimu na POS'**
  String get barAndKitchen;

  /// No description provided for @fleetAndTransport.
  ///
  /// In sw, this message translates to:
  /// **'Magari na Usafiri'**
  String get fleetAndTransport;

  /// No description provided for @finance.
  ///
  /// In sw, this message translates to:
  /// **'Fedha'**
  String get finance;

  /// No description provided for @billingAndInvoices.
  ///
  /// In sw, this message translates to:
  /// **'Bili na Ankara'**
  String get billingAndInvoices;

  /// No description provided for @inventory.
  ///
  /// In sw, this message translates to:
  /// **'Stoo na Bidhaa'**
  String get inventory;

  /// No description provided for @assetsAndTools.
  ///
  /// In sw, this message translates to:
  /// **'Mali na Zana'**
  String get assetsAndTools;

  /// No description provided for @staffAndAccess.
  ///
  /// In sw, this message translates to:
  /// **'Wafanyakazi na Ruhusa'**
  String get staffAndAccess;

  /// No description provided for @settings.
  ///
  /// In sw, this message translates to:
  /// **'Mipangilio'**
  String get settings;

  /// No description provided for @signOut.
  ///
  /// In sw, this message translates to:
  /// **'Ondoka'**
  String get signOut;

  /// No description provided for @signIn.
  ///
  /// In sw, this message translates to:
  /// **'Ingia'**
  String get signIn;

  /// No description provided for @staffLogin.
  ///
  /// In sw, this message translates to:
  /// **'Kuingia kwa Wafanyakazi'**
  String get staffLogin;

  /// No description provided for @fourDigitPin.
  ///
  /// In sw, this message translates to:
  /// **'PIN ya Namba 4'**
  String get fourDigitPin;

  /// No description provided for @enterFourDigitPin.
  ///
  /// In sw, this message translates to:
  /// **'Weka PIN ya namba 4 (huingia moja kwa moja)'**
  String get enterFourDigitPin;

  /// No description provided for @staffCode.
  ///
  /// In sw, this message translates to:
  /// **'Namba ya Mfanyakazi'**
  String get staffCode;

  /// No description provided for @emailLogin.
  ///
  /// In sw, this message translates to:
  /// **'Ingia kwa Barua Pepe'**
  String get emailLogin;

  /// No description provided for @barStaff.
  ///
  /// In sw, this message translates to:
  /// **'Wahudumu'**
  String get barStaff;

  /// No description provided for @mostUsed.
  ///
  /// In sw, this message translates to:
  /// **'Wanaotumika Sana'**
  String get mostUsed;

  /// No description provided for @workingTodayAs.
  ///
  /// In sw, this message translates to:
  /// **'Unafanya kazi leo kama:'**
  String get workingTodayAs;

  /// No description provided for @provisionBarTerminal.
  ///
  /// In sw, this message translates to:
  /// **'Washa Kituo cha POS'**
  String get provisionBarTerminal;

  /// No description provided for @barQueue.
  ///
  /// In sw, this message translates to:
  /// **'Foleni ya Oda'**
  String get barQueue;

  /// No description provided for @orders.
  ///
  /// In sw, this message translates to:
  /// **'Oda'**
  String get orders;

  /// No description provided for @tables.
  ///
  /// In sw, this message translates to:
  /// **'Meza'**
  String get tables;

  /// No description provided for @menu.
  ///
  /// In sw, this message translates to:
  /// **'Menyu'**
  String get menu;

  /// No description provided for @shift.
  ///
  /// In sw, this message translates to:
  /// **'Zamu'**
  String get shift;

  /// No description provided for @bartender.
  ///
  /// In sw, this message translates to:
  /// **'Mhudumu wa Baa'**
  String get bartender;

  /// No description provided for @waiter.
  ///
  /// In sw, this message translates to:
  /// **'Mhudumu'**
  String get waiter;

  /// No description provided for @cashier.
  ///
  /// In sw, this message translates to:
  /// **'Keshia'**
  String get cashier;

  /// No description provided for @kitchenChef.
  ///
  /// In sw, this message translates to:
  /// **'Mpishi / Jikoni'**
  String get kitchenChef;

  /// No description provided for @barSupervisor.
  ///
  /// In sw, this message translates to:
  /// **'Msimamizi wa Baa'**
  String get barSupervisor;

  /// No description provided for @manager.
  ///
  /// In sw, this message translates to:
  /// **'Meneja'**
  String get manager;

  /// No description provided for @save.
  ///
  /// In sw, this message translates to:
  /// **'Hifadhi'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In sw, this message translates to:
  /// **'Ghairi'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In sw, this message translates to:
  /// **'Thibitisha'**
  String get confirm;

  /// No description provided for @close.
  ///
  /// In sw, this message translates to:
  /// **'Funga'**
  String get close;

  /// No description provided for @search.
  ///
  /// In sw, this message translates to:
  /// **'Tafuta'**
  String get search;

  /// No description provided for @offline.
  ///
  /// In sw, this message translates to:
  /// **'NJE YA MTANDAO'**
  String get offline;

  /// No description provided for @online.
  ///
  /// In sw, this message translates to:
  /// **'MTANDAONI'**
  String get online;

  /// No description provided for @language.
  ///
  /// In sw, this message translates to:
  /// **'Lugha'**
  String get language;

  /// No description provided for @swahili.
  ///
  /// In sw, this message translates to:
  /// **'Kiswahili'**
  String get swahili;

  /// No description provided for @english.
  ///
  /// In sw, this message translates to:
  /// **'Kiingereza'**
  String get english;

  /// No description provided for @lightMode.
  ///
  /// In sw, this message translates to:
  /// **'Mwanga'**
  String get lightMode;

  /// No description provided for @darkMode.
  ///
  /// In sw, this message translates to:
  /// **'Giza'**
  String get darkMode;

  /// No description provided for @noDataFound.
  ///
  /// In sw, this message translates to:
  /// **'Hakuna taarifa zilizopatikana.'**
  String get noDataFound;

  /// No description provided for @loading.
  ///
  /// In sw, this message translates to:
  /// **'Inapakia...'**
  String get loading;

  /// No description provided for @errorOccurred.
  ///
  /// In sw, this message translates to:
  /// **'Hitilafu imetokea. Tafadhali jaribu tena.'**
  String get errorOccurred;
}

class _MagiqueL10nDelegate extends LocalizationsDelegate<MagiqueL10n> {
  const _MagiqueL10nDelegate();

  @override
  Future<MagiqueL10n> load(Locale locale) {
    return SynchronousFuture<MagiqueL10n>(lookupMagiqueL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'sw'].contains(locale.languageCode);

  @override
  bool shouldReload(_MagiqueL10nDelegate old) => false;
}

MagiqueL10n lookupMagiqueL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return MagiqueL10nEn();
    case 'sw':
      return MagiqueL10nSw();
  }

  throw FlutterError(
      'MagiqueL10n.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
