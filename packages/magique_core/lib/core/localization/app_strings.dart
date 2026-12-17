import '../models/app_models.dart';
import '../state/app_state.dart';

/// Centralized localization for Magique Business OS.
/// Uses plain, concise (1-3 word) everyday English and Swahili labels.
class AppStrings {
  final AppLanguage language;

  const AppStrings(this.language);

  static AppStrings of(AppLanguage language) => AppStrings(language);

  bool get isSwahili => language == AppLanguage.swahili;

  // Top Bar & Navigation
  String get searchPlaceholder => isSwahili ? 'Tafuta stika...' : 'Search item...';
  String get switchLanguage => isSwahili ? 'Badili Lugha' : 'Switch Language';
  String get english => 'English';
  String get swahili => 'Kiswahili';

  // Sidebar Menu Items
  String get workspaceTitle => isSwahili ? 'KAMPUNI' : 'WORKSPACE';
  String get switchDemoRole => isSwahili ? 'BADILI CHEO' : 'SWITCH ROLE';
  String get previewPermissions => isSwahili ? 'Angalia kurasa' : 'Preview pages';
  String get mainMenuHeader => isSwahili ? 'MENYU' : 'MENU';
  String get menuSystemHub => isSwahili ? 'Nyumbani' : 'Home';
  String get menuExecutiveDashboard => isSwahili ? 'Uongozi' : 'Executive';
  String get menuAssetManagement => isSwahili ? 'Vifaa' : 'Equipment';
  String get menuBarStock => isSwahili ? 'Baa' : 'Bar';
  String get menuInvoices => isSwahili ? 'Ankara' : 'Invoices';
  String get menuUsersAccess => isSwahili ? 'Wafanyakazi' : 'Users';
  String get menuSettings => isSwahili ? 'Mipangilio' : 'Settings';
  String get badgeSoon => isSwahili ? 'Inakuja' : 'Soon';
  String get securityStatusTitle => isSwahili ? 'Usalama' : 'Security';
  String get securityStatusSub => isSwahili ? 'Salama' : 'Protected';
  String get signOutTooltip => isSwahili ? 'Toka' : 'Sign Out';

  // System Hub / Home Screen
  String get hubEyebrow => isSwahili ? 'MAGIQUE • NYUMBANI' : 'MAGIQUE • HOME';
  String get hubTitle => isSwahili ? 'Mifumo ya Kazi' : 'Workspace Apps';
  String get hubSubtitle => '';

  // Screen 3.1: Master Asset Inventory Hub
  String get assetMasterEyebrow => isSwahili ? 'VIFAA VYOTE' : 'ALL ASSETS';
  String get assetMasterTitle => isSwahili ? 'Vifaa Vyote' : 'All Assets';
  String get assetMasterSubtitle => '';

  String greetingTimeOfDay(String name, {DateTime? now}) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour < 12) {
      return isSwahili ? 'HABARI ZA ASUBUHI, $name' : 'GOOD MORNING, $name';
    } else if (hour < 17) {
      return isSwahili ? 'HABARI ZA MCHANA, $name' : 'GOOD AFTERNOON, $name';
    } else {
      return isSwahili ? 'HABARI ZA JIONI, $name' : 'GOOD EVENING, $name';
    }
  }

  String greetingGoodMorning(String name) => isSwahili ? 'HABARI ZA ASUBUHI, $name' : 'GOOD MORNING, $name';
  String greetingGoodAfternoon(String name) => isSwahili ? 'HABARI ZA MCHANA, $name' : 'GOOD AFTERNOON, $name';
  String greetingGoodEvening(String name) => isSwahili ? 'HABARI ZA JIONI, $name' : 'GOOD EVENING, $name';
  String get hubQuestion => isSwahili ? 'Kazi ya leo' : 'Today\'s workspace';
  String get hubAuthorizedNote => '';
  String get hubSignedInAs => isSwahili ? 'MTUMIAJI' : 'SIGNED IN';
  String hubModulesCount(int count) => isSwahili ? 'SEHEMU $count' : '$count APPS';
  String get hubCardExecDesc => '';
  String get hubCardExecMeta => isSwahili ? 'TZS 86.4M / mwezi' : 'TZS 86.4M / mo';
  String get hubCardAssetsDesc => '';
  String get hubCardAssetsMeta => isSwahili ? 'Vifaa 126' : '126 items';
  String get hubCardBarDesc => '';
  String get hubCardBarMeta => isSwahili ? 'Stoo ya Baa' : 'Bar Stock';
  String get hubCardInvoicesDesc => '';
  String get hubCardInvoicesMeta => isSwahili ? 'Bili za Wateja' : 'Client Bills';
  String get hubCardUsersDesc => '';
  String get hubCardUsersMeta => isSwahili ? 'Wafanyakazi 24' : '24 staff';
  String get hubRecentActivityTitle => isSwahili ? 'Shughuli za Hivi' : 'Recent Activity';
  String get hubPrivateToYou => isSwahili ? 'Yako pekee' : 'Private';
  String get hubRecentActivitySub => '';
  String get hubActivityLoginTitle => isSwahili ? 'Umeingia salama' : 'Signed in';
  String get hubActivityLoginSub => 'Mikocheni, Dar';
  String get hubActivityJustNow => isSwahili ? 'Sasa hivi' : 'Just now';
  String get hubActivityPrevTitle => isSwahili ? 'Kikao kilichopita' : 'Previous session';
  String get hubActivityPrevSub => isSwahili ? 'Hakuna tatizo' : 'No alerts';
  String get hubActivityYesterday => isSwahili ? 'Jana' : 'Yesterday';
  String get hubAuthorizedWorkspaceBadge => isSwahili ? 'IMERUHUSIWA' : 'AUTHORIZED';

  // Executive Dashboard Screen
  String get execEyebrow => isSwahili ? 'UONGOZI' : 'EXECUTIVE';
  String get execTitle => isSwahili ? 'Ripoti Kuu' : 'Executive Summary';
  String get execSubtitle => '';
  String get execPeriodLast30 => isSwahili ? 'Siku 30' : 'Last 30 days';
  String get execKpiAssetValue => isSwahili ? 'Thamani ya Vifaa' : 'Asset Value';
  String get execKpiAssetValueSub => isSwahili ? '+4.8% mwezi huu' : '+4.8% this month';
  String get execKpiRevenue => isSwahili ? 'Mapato ya Mwezi' : 'Monthly Revenue';
  String get execKpiRevenueSub => isSwahili ? '+12.6% mwezi huu' : '+12.6% this month';
  String get execKpiUnpaidInvoices => isSwahili ? 'Madeni' : 'Unpaid Bills';
  String get execKpiUnpaidInvoicesSub => isSwahili ? '8 bili · 3 zimechelewa' : '8 bills · 3 overdue';
  String get execKpiStockVariance => isSwahili ? 'Tofauti ya Stoo' : 'Stock Variance';
  String get execKpiStockVarianceSub => isSwahili ? '-2.3% ukaguzi' : '-2.3% review';
  String get execChartTitle => isSwahili ? 'Mauzo vs Stoo' : 'Sales vs Stock';
  String get execChartSubtitle => '';
  String get execRevenueMixTitle => isSwahili ? 'Mapato kwa Kampuni' : 'Company Revenue';
  String get execRevenueMixSubtitle => '';

  // Users & Access Screen
  String get usersEyebrow => isSwahili ? 'WAFANYAKAZI' : 'STAFF & PIN';
  String get usersTitle => isSwahili ? 'Wafanyakazi & PIN' : 'Staff & Access';
  String get usersSubtitle => '';
  String get btnAddEmployee => isSwahili ? 'Ongeza Mfanyakazi' : 'Add Staff';
  String get usersKpiCompanies => isSwahili ? 'Makampuni' : 'Companies';
  String get usersKpiCompaniesSub => isSwahili ? 'Media, Baa & Events' : 'Media, Bar & Events';
  String get usersKpiPending => isSwahili ? 'Inasubiri Idhini' : 'Waiting Approval';
  String get usersKpiPendingSubNone => isSwahili ? 'Wote wapo hai' : 'All active';
  String usersKpiPendingSubCount(int count) => isSwahili ? '$count wanasubiri' : '$count waiting';
  String get usersKpiActiveTokens => isSwahili ? 'Wafanyakazi Hai' : 'Active Staff';
  String get usersKpiActiveTokensSub => isSwahili ? 'Wanatumia PIN' : '4-Digit PIN';
  String get usersKpiLocked => isSwahili ? 'Zilizofungwa' : 'Locked Accounts';
  String get usersKpiLockedSubNone => isSwahili ? 'Hakuna' : 'None locked';
  String get usersTabActive => isSwahili ? 'Wafanyakazi Hai' : 'Active Staff';
  String get usersTabPending => isSwahili ? 'Inasubiri Idhini' : 'Waiting Approval';
  String get usersTabLocked => isSwahili ? 'Zilizofungwa' : 'Locked';
  String get usersTabAudit => isSwahili ? 'Kumbukumbu' : 'Audit Log';

  // Settings Screen
  String get settingsEyebrow => isSwahili ? 'MIPANGILIO' : 'SETTINGS';
  String get settingsTitle => isSwahili ? 'Mipangilio' : 'Settings';
  String get settingsSubtitle => '';
  String get settingsCardCompany => isSwahili ? 'Taarifa za Kampuni' : 'Company Details';
  String get settingsLabelOperatingCompany => isSwahili ? 'Jina la Kampuni' : 'Company Name';
  String get settingsLabelHQ => isSwahili ? 'Ofisi Kuu' : 'Main Office';
  String get settingsLabelTIN => isSwahili ? 'Namba ya TIN' : 'TIN Number';
  String get settingsLabelVRN => isSwahili ? 'Namba ya VRN' : 'VRN Number';
  String get settingsLabelCurrency => isSwahili ? 'Sarafu' : 'Currency';
  String get settingsLabelContact => isSwahili ? 'Mawasiliano' : 'Contact';
  String get settingsCardPolicies => isSwahili ? 'Sera za Usalama' : 'Security Rules';
  String get settingsPolicyDualPin => isSwahili ? 'PIN Mbili Kutoa Vifaa' : 'Dual PIN Checkout';
  String get settingsPolicyDualPinSub => isSwahili ? 'Mtoa na mpokeaji' : 'Issuer + receiver PIN';
  String get settingsPolicyBarTicket => isSwahili ? 'Tiketi Kabla ya Kutoa' : 'Ticket Before Pour';
  String get settingsPolicyBarTicketSub => isSwahili ? 'Bila oda usitoe' : 'Order required';
  String get settingsPolicyBlindAudit => isSwahili ? 'Hesabu ya Siri' : 'Blind Count';
  String get settingsPolicyBlindAuditSub => isSwahili ? 'Ficha idadi stoo' : 'Hide expected count';
  String get settingsPolicyInvoicing => isSwahili ? 'Usifute Ankara' : 'Lock Invoices';
  String get settingsPolicyInvoicingSub => isSwahili ? 'Namba hazirukwi' : 'Keep sequence';
  String get settingsPolicyPinRotation => isSwahili ? 'Badili PIN Miezi 3' : '90-Day PIN Reset';
  String get settingsPolicyPinRotationSub => isSwahili ? 'Kila robo mwaka' : 'Quarterly refresh';

  // Coming Soon Screen
  String get comingSoonBadge => isSwahili ? 'INAKUJA KARIBUNI' : 'COMING SOON';
  String get comingSoonFeaturesHeader => isSwahili ? 'VIPENGELE VIPYA' : 'PLANNED FEATURES';
  String get btnBackToHub => isSwahili ? 'Rudi Nyumbani' : 'Back Home';

  // Login Screen
  String get loginBadge => isSwahili ? 'MAGIQUE OS' : 'MAGIQUE OS';
  String get loginHeroLine1 => isSwahili ? 'Mfumo mmoja.\n' : 'One workspace.\n';
  String get loginHeroLine2 => isSwahili ? 'Kazi rahisi.' : 'Fast operations.';
  String get loginHeroSubtitle => isSwahili ? 'Vifaa, baa, na bili.' : 'Assets, bar, and bills.';
  String get loginTrustTitle => isSwahili ? 'Ufikiaji wa Cheo' : 'Role Access';
  String get loginTrustSubtitle => isSwahili ? 'Kila hatua inarekodiwa' : 'Actions recorded';
  String get loginWelcomeBack => isSwahili ? 'KARIBU' : 'WELCOME';
  String get loginTitle => isSwahili ? 'Ingia' : 'Sign In';
  String get loginSubtitle => isSwahili ? 'Barua pepe na nywila' : 'Email & password';
  String get loginEmailLabel => isSwahili ? 'Barua Pepe' : 'Email';
  String get loginEmailHint => 'juma@magique.co.tz';
  String get loginPasswordLabel => isSwahili ? 'Nywila' : 'Password';
  String get loginPasswordHint => isSwahili ? 'Weka nywila' : 'Enter password';
  String get loginShow => isSwahili ? 'Onyesha' : 'Show';
  String get loginHide => isSwahili ? 'Ficha' : 'Hide';
  String get loginKeepSignedIn => isSwahili ? 'Nikumbuke' : 'Keep signed in';
  String get loginForgotPassword => isSwahili ? 'Umesahau nywila?' : 'Forgot password?';
  String get loginForgotMessage => isSwahili ? 'Wasiliana na Admin' : 'Contact Admin';
  String get loginBtnSubmit => isSwahili ? 'Ingia' : 'Sign In';
  String get loginBtnSelfRegister => isSwahili ? 'Jisajili' : 'Register';
  String get loginDemoHeader => isSwahili ? 'MAJARIBIO' : 'DEMO ACCOUNTS';
  String get loginPasswordNotice => isSwahili ? 'Herufi 8+, namba, alama' : '8+ chars, number, symbol';

  // Google SSO & Terminal PIN Modernized Strings
  String get loginGoogleBtn => isSwahili ? 'Endelea na Google' : 'Continue with Google';
  String get loginTerminalBtn => isSwahili ? 'Namba ya Siri (PIN)' : '4-Digit PIN';
  String get loginOrDivider => isSwahili ? 'au' : 'or';
  String get loginEmergencyPassword => isSwahili ? 'Tumia Neno la Siri' : 'Use Password';
  String get loginSetPinTitle => isSwahili ? 'Weka PIN' : 'Set 4-Digit PIN';
  String get loginSetPinSubtitle => isSwahili ? 'Kwa idhini za haraka' : 'For fast sign-off';
  String get loginTerminalHeader => isSwahili ? 'Ingia kwa PIN' : 'PIN Sign-In';
  String get loginTerminalDesc => isSwahili ? 'Namba ya Staff na PIN' : 'Staff ID & PIN';

  // Screen Tabs (Asset Management)
  String get tabAllItems => isSwahili ? 'Vifaa Vyote' : 'All Assets';
  String get tabRegisterNew => isSwahili ? 'Ongeza Kifaa' : 'Add Asset';
  String get tabDispatch => isSwahili ? 'Toa Kazini' : 'Check Out';
  String get tabReturn => isSwahili ? 'Pokea Kurudi' : 'Check In';
  String get tabRepairs => isSwahili ? 'Matengenezo' : 'In Repair';
  String get tabPrintSticker => isSwahili ? 'Chapa Stika' : 'Print Tag';
  String get tabItemsSummary => isSwahili ? 'Muhtasari' : 'Summary';
  String get tabMyItems => isSwahili ? 'Vifaa Vyangu' : 'With Me';

  // Eyebrows
  String get eyebrowOwner => isSwahili ? 'VIFAA VYOTE' : 'ALL ASSETS';
  String get eyebrowStore => isSwahili ? 'STOO' : 'STORE';
  String get eyebrowHead => isSwahili ? 'MAOMBI' : 'REQUESTS';
  String get eyebrowEmployee => isSwahili ? 'VIFAA VYANGU' : 'WITH ME';
  String get eyebrowAuditor => isSwahili ? 'UHAKIKI' : 'CYCLE COUNT';
  String get eyebrowDefault => isSwahili ? 'VIFAA' : 'ASSETS';

  // Screen Titles
  String get titleOwner => isSwahili ? 'Vifaa Vyote' : 'All Assets';
  String get titleStore => isSwahili ? 'Stoo ya Vifaa' : 'Asset Store';
  String get titleHead => isSwahili ? 'Maombi ya Vifaa' : 'Asset Requests';
  String get titleEmployee => isSwahili ? 'Vifaa Vyangu' : 'With Me';
  String get titleAuditor => isSwahili ? 'Hesabu ya Stoo' : 'Cycle Count';
  String get titleDefault => isSwahili ? 'Vifaa' : 'Assets';

  // Screen Subtitles (empty to eliminate multi-sentence header clutter)
  String get subtitleOwner => '';
  String get subtitleStore => '';
  String get subtitleHead => '';
  String get subtitleEmployee => '';
  String get subtitleDefault => '';

  // Quick Register Tab
  String get registerTitle => isSwahili ? 'Sajili Kifaa' : 'Add Asset';
  String get registerSubtitle => '';
  String get chipSerialized => isSwahili ? 'Kina Serial' : 'Serialized';
  String get chipBulk => isSwahili ? 'Vya Jumla' : 'Bulk Items';
  String get fieldEquipmentName => isSwahili ? 'Jina la Kifaa' : 'Item Name';
  String get hintEquipmentName => isSwahili ? 'mf. Sony FX6' : 'e.g. Sony FX6';
  String get fieldCategory => isSwahili ? 'Aina' : 'Category';
  String get fieldQuantity => isSwahili ? 'Idadi' : 'Quantity';
  String get fieldSerialNumber => isSwahili ? 'Serial #' : 'Serial #';
  String get fieldBatchCode => isSwahili ? 'Kundi (Hiari)' : 'Batch Code';
  String get fieldValueTzs => isSwahili ? 'Thamani (TZS)' : 'Value (TZS)';
  String get fieldStorageRack => isSwahili ? 'Mahali' : 'Place';
  String get hintStorageRack => isSwahili ? 'mf. Stoo Kuu' : 'e.g. Main Store';
  String btnRegisterItem(String tag) => isSwahili ? 'Hifadhi ($tag)' : 'Save ($tag)';
  String btnRegisterGear(String tag) => btnRegisterItem(tag);
  String get previewStickerTitle => isSwahili ? 'Mfano wa Stika' : 'Tag Preview';
  String get previewStickerSubtitle => '';

  // Dispatch Tab
  String get dispatchTitle => isSwahili ? 'Toa Vifaa' : 'Check Out';
  String get dispatchSubtitle => '';
  String get fieldJobName => isSwahili ? 'Kazi / Tukio' : 'Event / Job';
  String get hintJobName => isSwahili ? 'mf. Harusi Masaki' : 'e.g. Masaki Wedding';
  String get fieldSelectAsset => isSwahili ? 'Chagua Kifaa' : 'Select Asset';
  String get fieldQuantityToLoad => isSwahili ? 'Idadi' : 'Quantity';
  String get fieldCustodian => isSwahili ? 'Mpokeaji' : 'With Staff';
  String get btnDispatchWithPin => isSwahili ? 'Toa kwa PIN' : 'Issue (PIN)';
  String get activeDispatchesTitle => isSwahili ? 'Kwenye Kazi' : 'At Event';
  String get activeDispatchesSubtitle => '';
  String get emptyDispatches => isSwahili ? 'Vyote vipo stoo' : 'All in store';
  String get btnReturnShort => isSwahili ? 'Rudisha' : 'Return';

  // PIN Dialog
  String get pinDialogTitle => isSwahili ? 'Weka PIN' : 'Enter PIN';
  String get pinDialogSubtitle => '';
  String get pinLabelStoreKeeper => isSwahili ? 'PIN ya Stoo' : 'Store PIN';
  String pinLabelRecipient(String name) => isSwahili ? 'PIN: $name' : 'PIN: $name';
  String get btnConfirmDispatch => isSwahili ? 'Thibitisha' : 'Confirm';
  String get btnCancel => isSwahili ? 'Ghairi' : 'Cancel';
  String get pinInvalidMsg => isSwahili ? 'PIN si sahihi' : 'Wrong PIN';

  // Return Check-In Tab
  String get returnTitle => isSwahili ? 'Rudisha Haraka' : 'Quick Return';
  String get returnSubtitle => '';
  String get fieldSelectReturnAsset => isSwahili ? 'Chagua Kifaa' : 'Select Asset';
  String get fieldQtyReturned => isSwahili ? 'Idadi' : 'Quantity';
  String get switchDamaged => isSwahili ? 'Kimeharibika?' : 'Damaged?';
  String get switchDamagedSubtitle => isSwahili ? 'Peleka kwa fundi' : 'Send to repair';
  String get fieldDamageNotes => isSwahili ? 'Tatizo' : 'Damage Note';
  String get hintDamageNotes => isSwahili ? 'mf. Waya umekatika' : 'e.g. Broken cable';
  String get btnRouteToRepair => isSwahili ? 'Peleka Fundi' : 'Send to Repair';
  String get btnCompleteCleanReturn => isSwahili ? 'Pokea Salama' : 'Mark Returned';
  String get outOfStoreTitle => isSwahili ? 'Viko Nje' : 'Out Now';
  String get outOfStoreSubtitle => '';
  String get allItemsAccounted => isSwahili ? 'Vyote vimerudi' : 'All returned';
  String get btnSelectThis => isSwahili ? 'Chagua' : 'Select';

  // Workshop & Repairs Tab
  String get workshopTitle => isSwahili ? 'Matengenezo' : 'In Repair';
  String get workshopSubtitle => '';
  String get fieldSelectDamagedAsset => isSwahili ? 'Chagua Kifaa' : 'Select Asset';
  String get fieldRepairCost => isSwahili ? 'Gharama (TZS)' : 'Repair Cost';
  String get fieldReceiptNo => isSwahili ? 'Risiti #' : 'Receipt #';
  String get hintReceiptNo => isSwahili ? 'mf. RISITI-44' : 'e.g. RCP-44';
  String get fieldWorkDone => isSwahili ? 'Kazi Iliyofanywa' : 'Repair Notes';
  String get hintWorkDone => isSwahili ? 'mf. Waya umebadilishwa' : 'e.g. Cable replaced';
  String get btnSettleRepair => isSwahili ? 'Lipa & Rudisha' : 'Pay & Restore';
  String get repairsQueueTitle => isSwahili ? 'Kwa Fundi' : 'In Repair';
  String get repairsQueueSubtitle => '';
  String get zeroRepairsMsg => isSwahili ? 'Vyote ni vizima' : 'None in repair';
  String get btnPayFundi => isSwahili ? 'Lipa Fundi' : 'Pay Repair';
  String settleSuccessMsg(String invoice) =>
      isSwahili ? 'Imelipwa ($invoice)' : 'Settled ($invoice)';

  // Holding Portfolio Tab
  String get kpiTotalValue => isSwahili ? 'Thamani Yote' : 'Total Value';
  String get kpiTotalValueSub => isSwahili ? 'Kampuni zote' : 'All units';
  String get kpiTotalCount => isSwahili ? 'Vifaa Vyote' : 'All Assets';
  String get kpiTotalCountSub => isSwahili ? 'Vimesajiliwa' : 'Tracked';
  String get kpiInField => isSwahili ? 'Kwenye Kazi' : 'At Event';
  String get kpiInFieldSub => isSwahili ? 'Kazini & wafanyakazi' : 'Jobs & staff';
  String get kpiInRepair => isSwahili ? 'Matengenezo' : 'In Repair';
  String get kpiInRepairSubAlert => isSwahili ? 'Kwa fundi' : 'Needs repair';
  String get kpiInRepairSubOk => isSwahili ? 'Vyote vizima' : 'All ready';
  String get subsidiariesTitle => isSwahili ? 'Kwa Kampuni' : 'By Company';

  // My Items Screen
  String myItemsTitle(String name) => isSwahili ? 'Vifaa Vyangu ($name)' : 'With Me ($name)';
  String myGearTitle(String name) => myItemsTitle(name);
  String get myItemsSubtitle => '';
  String get myGearSubtitle => '';
  String get myItemsEmpty => isSwahili ? 'Huna kifaa' : 'No assets assigned';
  String get myGearEmpty => myItemsEmpty;

  // Value Breakdown Criteria
  String get valueBreakdownTitle => isSwahili ? 'Thamani' : 'Book Value';
  String get valueBreakdownSubtitle => '';
  String get originalCostLabel => isSwahili ? 'Bei ya Kununua' : 'Purchase Cost';
  String get purchaseDateLabel => isSwahili ? 'Tarehe' : 'Purchase Date';
  String get usefulLifeLabel => isSwahili ? 'Muda wa Matumizi' : 'Useful Life';
  String get monthlyWearLabel => isSwahili ? 'Uchakavu / Mwezi' : 'Monthly Wear';
  String get currentBookValueLabel => isSwahili ? 'Thamani ya Sasa' : 'Current Value';
  String get valueFormulaExpl => '';

  // Industrial Label Tab
  String get stickerStudioTitle => isSwahili ? 'Chapa Stika' : 'Print Tags';
  String get stickerStudioSubtitle => '';
  String get selectAssetForSticker => isSwahili ? 'CHAGUA STIKA' : 'SELECT TAG';
  String get fieldTargetAsset => isSwahili ? 'Kifaa' : 'Item';
  String get btnPrintStickerDirect => isSwahili ? 'Chapa Stika' : 'Print Tag';
  String get btnZplCode => isSwahili ? 'Kodi ZPL' : 'ZPL Code';
  String get btnTsplCode => isSwahili ? 'Kodi TSPL' : 'TSPL Code';

  // Asset Master Tab & Table
  String get searchGunHint => isSwahili ? 'Skani au andika stika (MQ-)...' : 'Scan or type tag (MQ-)...';
  String get btnScanCamera => isSwahili ? 'Skani Stika' : 'Scan Tag';
  String get allCompaniesChip => isSwahili ? 'Zote' : 'All';
  String itemsActiveInStore(int count) => isSwahili ? '$count Vipo Stoo' : '$count In Store';
  String get btnBatchPrint => isSwahili ? 'Chapa Zote' : 'Batch Print';
  String get tooltipCardView => isSwahili ? 'Kadi' : 'Cards';
  String get tooltipTableView => isSwahili ? 'Jedwali' : 'Table';

  // Table Columns
  String get colTag => isSwahili ? 'STIKA' : 'TAG';
  String get colName => isSwahili ? 'JINA' : 'NAME';
  String get colCategory => isSwahili ? 'AINA' : 'CATEGORY';
  String get colValue => isSwahili ? 'THAMANI' : 'VALUE';
  String get colStatus => isSwahili ? 'HALI' : 'STATUS';
  String get colAvailable => isSwahili ? 'STOO' : 'IN STORE';
  String get colCustodian => isSwahili ? 'ANACHO' : 'HOLDER';
  String get colActions => isSwahili ? 'VITENDO' : 'ACTIONS';
  String get inStoreStatus => isSwahili ? 'Kipo Stoo' : 'In Store';
  String get bulkItemBadge => isSwahili ? 'Vya Jumla' : 'Bulk';

  // Card Tooltips
  String get tooltipAudit => isSwahili ? 'Historia' : 'History';
  String get tooltipPrint => isSwahili ? 'Chapa Stika' : 'Print Tag';
  String get tooltipQuickDispatch => isSwahili ? 'Toa Kazini' : 'Check Out';
  String custodianPrefix(String name) => isSwahili ? 'Na: $name' : 'With: $name';
  String get repairPendingNote => isSwahili ? 'Inasubiri fundi' : 'Needs repair';

  // Audit Dialog
  String auditDialogTitle(String tag) => isSwahili ? 'Historia: $tag' : 'History: $tag';
  String get auditBarcodeLabel => isSwahili ? 'BARCODE' : 'BARCODE';
  String get auditCurrentStatusLabel => isSwahili ? 'HALI' : 'STATUS';
  String get auditTimelineHeader => isSwahili ? 'HISTORIA' : 'TIMELINE';
  String get btnClose => isSwahili ? 'Funga' : 'Close';

  // Hardware Tag Scanner
  String get scannerTitle => isSwahili ? 'Skani Stika' : 'Scan Tag';
  String get scannerSubtitle => '';
  String get scannerAlignHint => isSwahili ? 'WEKA STIKA' : 'SCAN TAG';
  String get scannerDemoPrompt => isSwahili ? 'CHAGUA MFANO:' : 'QUICK PICK:';
  String get btnSelectThisAsset => isSwahili ? 'Chagua' : 'Select';

  // Batch Print Dialog
  String batchPrintTitle(int count) => isSwahili ? 'Chapa Stika ($count)' : 'Print Tags ($count)';
  String get batchPrintSubtitle => '';
  String get stickerSizeLabel => isSwahili ? 'UKUBWA' : 'TAG SIZE';
  String batchPrintNotice(int count) => isSwahili ? 'Stika $count' : '$count tags';
  String get btnDownloadZpl => isSwahili ? 'Pakua ZPL' : 'Save ZPL';
  String get btnPrintAll => isSwahili ? 'Chapa Zote' : 'Print All';

  // Multi-Company & Permission Matrix Strings
  String get allCompaniesHolding => isSwahili ? 'Kampuni Zote' : 'All Companies';
  String get selectCompanyView => isSwahili ? 'Chagua Kampuni' : 'Select Company';
  String get btnRegisterNewCompany => isSwahili ? 'Ongeza Kampuni' : 'Add Company';
  String get dialogNewCompanyTitle => isSwahili ? 'Sajili Kampuni' : 'Add Company';
  String get dialogNewCompanySubtitle => '';
  String get fieldCompanyName => isSwahili ? 'Jina la Kampuni *' : 'Company Name *';
  String get hintCompanyName => isSwahili ? 'mf. Magique Events' : 'e.g. Magique Events';
  String get fieldCompanyCode => isSwahili ? 'Kifupi *' : 'Code *';
  String get hintCompanyCode => 'MQ-EVT';
  String get fieldBusinessType => isSwahili ? 'Aina *' : 'Type *';
  String get hintBusinessType => isSwahili ? 'mf. Baa, Media' : 'e.g. Bar, Media';
  String get fieldOfficeLocation => isSwahili ? 'Mahali *' : 'Location *';
  String get hintOfficeLocation => 'Masaki, Dar';
  String get fieldTin => isSwahili ? 'TIN (Hiari)' : 'TIN (Optional)';
  String get fieldVrn => isSwahili ? 'VRN (Hiari)' : 'VRN (Optional)';
  String get btnSaveCompany => isSwahili ? 'Hifadhi' : 'Save Company';

  // Permission Matrix Modal Strings
  String permissionsForStaff(String name) => isSwahili ? 'Ruhusa: $name' : 'Access: $name';
  String get permissionModalSubtitle => '';
  String get groupAssetPermissions => isSwahili ? '1. VIFAA' : '1. EQUIPMENT';
  String get groupExecutivePermissions => isSwahili ? '2. UONGOZI' : '2. EXECUTIVE';
  String get groupUserPermissions => isSwahili ? '3. WAFANYAKAZI' : '3. STAFF';
  String get groupOpsPermissions => isSwahili ? '4. BAA & BILI' : '4. BAR & BILLS';
  String get btnSavePermissions => isSwahili ? 'Hifadhi' : 'Save Access';

  // Capability Labels
  String capabilityLabel(UserCapability cap) {
    switch (cap) {
      case UserCapability.viewAssets:
        return isSwahili ? 'Ona vifaa' : 'View assets';
      case UserCapability.createAssets:
        return isSwahili ? 'Ongeza vifaa' : 'Add assets';
      case UserCapability.editAssets:
        return isSwahili ? 'Hariri vifaa' : 'Edit assets';
      case UserCapability.deleteAssets:
        return isSwahili ? 'Futa vifaa' : 'Delete assets';
      case UserCapability.dispatchAssets:
        return isSwahili ? 'Toa vifaa' : 'Check out assets';
      case UserCapability.checkInAssets:
        return isSwahili ? 'Pokea vifaa' : 'Check in assets';
      case UserCapability.sendToRepair:
        return isSwahili ? 'Peleka fundi' : 'Send to repair';
      case UserCapability.settleRepairPayment:
        return isSwahili ? 'Lipa fundi' : 'Pay repair';
      case UserCapability.printLabels:
        return isSwahili ? 'Chapa stika' : 'Print tags';
      case UserCapability.viewAssetFinancials:
        return isSwahili ? 'Ona thamani' : 'View values';
      case UserCapability.viewExecutiveDashboard:
        return isSwahili ? 'Ona ripoti kuu' : 'View executive';
      case UserCapability.switchCompanyView:
        return isSwahili ? 'Badili kampuni' : 'Switch company';
      case UserCapability.registerNewCompany:
        return isSwahili ? 'Ongeza kampuni' : 'Add company';
      case UserCapability.viewStaffList:
        return isSwahili ? 'Ona wafanyakazi' : 'View staff';
      case UserCapability.provisionStaff:
        return isSwahili ? 'Ongeza mfanyakazi' : 'Add staff';
      case UserCapability.activateStaff:
        return isSwahili ? 'Kubali akaunti' : 'Approve staff';
      case UserCapability.lockUnlockStaff:
        return isSwahili ? 'Funga akaunti' : 'Lock account';
      case UserCapability.modifyPermissions:
        return isSwahili ? 'Badili ruhusa' : 'Edit access';
      case UserCapability.viewSecurityAuditLogs:
        return isSwahili ? 'Ona kumbukumbu' : 'View audit log';
      case UserCapability.accessBarInventory:
        return isSwahili ? 'Moduli ya Baa' : 'Bar access';
      case UserCapability.accessInvoicing:
        return isSwahili ? 'Moduli ya Bili' : 'Billing access';
      case UserCapability.modifyCompanySettings:
        return isSwahili ? 'Badili mipangilio' : 'Edit settings';
    }
  }

  // Universal Asset Class Labels
  String assetClassLabel(AssetClass assetClass) {
    switch (assetClass) {
      case AssetClass.all:
        return isSwahili ? 'Zote' : 'All Assets';
      case AssetClass.mediaAndProduction:
        return isSwahili ? 'Media & Sauti' : 'Media & Audio';
      case AssetClass.itAndOffice:
        return isSwahili ? 'Kompyuta' : 'IT & Office';
      case AssetClass.hospitalityAndMachinery:
        return isSwahili ? 'Baa & Mitambo' : 'Bar & Machines';
      case AssetClass.vehiclesAndFleet:
        return isSwahili ? 'Magari' : 'Vehicles';
      case AssetClass.bulkAndConsumables:
        return isSwahili ? 'Vya Jumla' : 'Bulk & Cables';
    }
  }

  // Dynamic Class Form Labels
  String get fieldAssetClass => isSwahili ? 'Aina Kuu *' : 'Category *';
  String get fieldPlateNumber => isSwahili ? 'Namba ya Gari' : 'Plate #';
  String get hintPlateNumber => 'T 482 DXC';
  String get fieldMileageKm => isSwahili ? 'Kilomita (Km)' : 'Mileage (Km)';
  String get fieldProcessor => isSwahili ? 'CPU' : 'Processor';
  String get hintProcessor => 'M3 / i7';
  String get fieldRamGb => isSwahili ? 'RAM (GB)' : 'RAM (GB)';
  String get fieldStorageSsd => isSwahili ? 'SSD' : 'Storage';
  String get hintStorageSsd => '512GB';
  String get fieldVoltage => isSwahili ? 'Umeme (V)' : 'Voltage';
  String get hintVoltage => '240V';
  String get fieldRefrigerant => isSwahili ? 'Gesi ya Jokofu' : 'Refrigerant';
  String get hintRefrigerant => 'R134a';
  String get fieldLensMount => isSwahili ? 'Mount ya Lenzi' : 'Lens Mount';
  String get hintLensMount => 'E-Mount';
  String get fieldDepreciationYears => isSwahili ? 'Miaka' : 'Life (Years)';
  String get fieldSalvageValue => isSwahili ? 'Thamani Mwisho' : 'Salvage Value';
  String get bookValueLabel => isSwahili ? 'Thamani' : 'Book Value';

  // ---------------------------------------------------------------------------
  // Shared Concise Labels (POS, Ops, Client Portal, Step-Up PIN, Actions)
  // ---------------------------------------------------------------------------

  // Step-Up PIN & Security
  String get enterPin => isSwahili ? 'Weka PIN' : 'Enter PIN';
  String get confirmLabel => isSwahili ? 'Thibitisha' : 'Confirm';
  String get cancelLabel => isSwahili ? 'Ghairi' : 'Cancel';
  String get verifyingPin => isSwahili ? 'Inahakiki...' : 'Verifying...';
  String get pinSummaryLabel => isSwahili ? 'MUHTASARI' : 'AUTHORIZATION SUMMARY';
  String get fourDigitPin => isSwahili ? 'Namba ya Siri' : '4-Digit PIN';

  // Common Actions & Form Toggles
  String get moreOptions => isSwahili ? 'Zaidi' : 'More Options';
  String get moreDetails => isSwahili ? 'Maelezo Zaidi' : 'More Details';
  String get usePassword => isSwahili ? 'Tumia Neno la Siri' : 'Use Password';
  String get customAccess => isSwahili ? 'Ruhusa Maalum' : 'Custom Access';
  String get technicalSetup => isSwahili ? 'Mipangilio ya Kiufundi' : 'Technical Setup';
  String get saveLabel => isSwahili ? 'Hifadhi' : 'Save';
  String get refreshLabel => isSwahili ? 'Sasisha' : 'Refresh';
  String get scanTagLabel => isSwahili ? 'Skani Stika' : 'Scan Tag';

  // Bar & POS
  String get barOrderTab => isSwahili ? 'Oda' : 'Order';
  String get barCashierTab => isSwahili ? 'Keshia' : 'Cashier';
  String get barQueueTab => isSwahili ? 'Foleni ya Oda' : 'Order Queue';
  String get barShiftTab => isSwahili ? 'Zamu' : 'Shift';
  String get barShiftCash => isSwahili ? 'Hesabu ya Siku' : 'Shift Cash';
  String get barOpenShift => isSwahili ? 'Fungua Zamu' : 'Open Shift';
  String get barCloseShift => isSwahili ? 'Funga Zamu' : 'Close Shift';
  String get barStockTab => isSwahili ? 'Stoo ya Mauzo' : 'Outlet Stock';
  String get barGuestsTab => isSwahili ? 'Wageni & Ofa' : 'Guests';
  String get deliveryReceiptRef => isSwahili ? 'Risiti ya Mzigo' : 'Delivery Receipt #';

  // Field Ops & Equipment Statuses
  String get statusInStore => isSwahili ? 'Kipo Stoo' : 'In Store';
  String get statusAtEvent => isSwahili ? 'Kwenye Kazi' : 'At Event';
  String get statusWithStaff => isSwahili ? 'Kwa Mfanyakazi' : 'With Staff';
  String get statusInRepair => isSwahili ? 'Matengenezo' : 'In Repair';
  String get statusWaitingApproval => isSwahili ? 'Inasubiri Idhini' : 'Waiting Approval';
  String get quickReturnLabel => isSwahili ? 'Rudisha Haraka' : 'Quick Return';
  String get gearRequestLabel => isSwahili ? 'Ombi la Vifaa' : 'Asset Request';
  String get duration2Hours => isSwahili ? 'Saa 2' : '2 hrs';
  String get duration4Hours => isSwahili ? 'Saa 4' : '4 hrs';
  String get durationToday => isSwahili ? 'Leo 17:00' : 'Today 17:00';
  String get durationCustom => isSwahili ? 'Tarehe/Saa' : 'Custom';
  String get durationLongTerm => isSwahili ? 'Muda Mrefu (Staff)' : 'Long-Term (Staff)';
  String get badgeAssigned => isSwahili ? 'Amekabidhiwa' : 'Assigned';
  String get badgeDueSoon => isSwahili ? 'Inakaribia' : 'Due Soon';
  String get badgeOverdue => isSwahili ? 'Imechelewa' : 'Overdue';
  String get assignedToMeTitle => isSwahili ? 'Vifaa Vyako (Muda Mrefu)' : 'Assigned to Me (Long-Term)';
  String get borrowedDueTitle => isSwahili ? 'Vya Kuazima (Kurudisha)' : 'Borrowed (Return Due)';
  String get btnReclaimAsset => isSwahili ? 'Rudisha Stoo' : 'Reclaim';
  String get cycleCountTitle => isSwahili ? 'Hesabu ya Stoo' : 'Cycle Count';
  String get repairsTitle => isSwahili ? 'Matengenezo' : 'Repairs';

  // Billing & Client Portal
  String get invoicesTitle => isSwahili ? 'Ankara' : 'Invoices';
  String get quotesTitle => isSwahili ? 'Nukuu' : 'Quotes';
  String get statementTitle => isSwahili ? 'Taarifa' : 'Statement';
  String get clientsLabel => isSwahili ? 'Wateja' : 'Clients';
  String get unpaidBillsLabel => isSwahili ? 'Madeni' : 'Unpaid Bills';
  String get downloadPdfLabel => isSwahili ? 'Pakua PDF' : 'Download PDF';
  String get printReceiptLabel => isSwahili ? 'Chapisha Risiti' : 'Print Receipt';
  String get statusPaid => isSwahili ? 'Imelipwa' : 'Paid';
  String get statusPartial => isSwahili ? 'Nusu' : 'Partial';
  String get statusOverdue => isSwahili ? 'Imechelewa' : 'Overdue';
  String get statusUnpaid => isSwahili ? 'Haijalipwa' : 'Unpaid';
  String get clientSyncError => isSwahili ? 'Imeshindwa kupakia taarifa' : 'Sync failed';
  String get clientNetworkError => isSwahili ? 'Tatizo la mtandao' : 'Network error';
}
