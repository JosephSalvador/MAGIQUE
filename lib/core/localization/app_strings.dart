import '../models/app_models.dart';
import '../state/app_state.dart';

/// Centralized localization for Magique Business OS.
/// Uses simple, plain, accessible everyday language in both English and Swahili.
/// Strictly avoids strong words, technical jargon, or overly academic phrasing.
class AppStrings {
  final AppLanguage language;

  const AppStrings(this.language);

  static AppStrings of(AppLanguage language) => AppStrings(language);

  bool get isSwahili => language == AppLanguage.swahili;

  // Top Bar & Navigation
  String get searchPlaceholder => isSwahili ? 'Tafuta chochote...' : 'Search anything...';
  String get switchLanguage => isSwahili ? 'Badili Lugha' : 'Switch Language';
  String get english => 'English';
  String get swahili => 'Kiswahili';

  // Sidebar Menu Items
  String get workspaceTitle => isSwahili ? 'KAMPUNI' : 'WORKSPACE';
  String get switchDemoRole => isSwahili ? 'BADILI NAFASI YA MTUMIAJI' : 'SWITCH DEMO ROLE';
  String get previewPermissions => isSwahili ? 'Angalia uwezo na kurasa' : 'Preview permissions and screens';
  String get mainMenuHeader => isSwahili ? 'MENYU KUU' : 'MAIN MENU';
  String get menuSystemHub => isSwahili ? 'Nyumbani' : 'Home';
  String get menuExecutiveDashboard => isSwahili ? 'Uongozi & Mapato' : 'Executive Dashboard';
  String get menuAssetManagement => isSwahili ? 'Usimamizi wa Vifaa' : 'Asset Management';
  String get menuBarStock => isSwahili ? 'Vinywaji & Baa (Inakuja)' : 'Bar Stock (Soon)';
  String get menuInvoices => isSwahili ? 'Bili & Malipo (Inakuja)' : 'Invoices (Soon)';
  String get menuUsersAccess => isSwahili ? 'Wafanyakazi & Ulinzi' : 'Users & Access';
  String get menuSettings => isSwahili ? 'Mipangilio' : 'Settings';
  String get badgeSoon => isSwahili ? 'Inakuja' : 'Soon';
  String get securityStatusTitle => isSwahili ? 'Hali ya Usalama' : 'Security status';
  String get securityStatusSub => isSwahili ? 'Mifumo yote imelindwa' : 'All systems protected';
  String get signOutTooltip => isSwahili ? 'Toka kwenye Mfumo' : 'Sign Out';

  // System Hub / Home Screen
  String get hubEyebrow => isSwahili ? 'MAGIQUE BUSINESS OS • NYUMBANI' : 'MAGIQUE BUSINESS OS • HOME';
  String get hubTitle => isSwahili ? 'Mifumo ya Kazi' : 'Workspace Apps';
  String get hubSubtitle => isSwahili ? 'Chagua sehemu ya kazi kuanza' : 'Select an authorized workspace to launch';

  // Screen 3.1: Master Asset Inventory Hub
  String get assetMasterEyebrow => isSwahili ? 'MAGIQUE BUSINESS OS • USIMAMIZI WA VIFAA' : 'MAGIQUE BUSINESS OS • ASSET OPERATIONS';
  String get assetMasterTitle => isSwahili ? 'Katalogi Kuu ya Vifaa' : 'Master Equipment Registry';
  String get assetMasterSubtitle => isSwahili
      ? 'Daftari la vifaa vyote, stoo, na umiliki'
      : 'Comprehensive directory of assets, real-time custody, and warehouse availability';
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
  String get hubQuestion => isSwahili ? 'Ungependa kusimamia nini leo?' : 'What would you like to manage today?';
  String get hubAuthorizedNote => isSwahili
      ? 'Unaona tu sehemu ulizoruhusiwa kulingana na cheo chako.'
      : 'Your workspace only shows modules authorized for your role.';
  String get hubSignedInAs => isSwahili ? 'UMEINGIA KAMA' : 'SIGNED IN AS';
  String hubModulesCount(int count) => isSwahili ? 'SEHEMU $count ZIMERUHUSIWA' : '$count MODULES ENABLED';
  String get hubCardExecDesc => isSwahili
      ? 'Taarifa za mkurugenzi, mapato ya mwezi, na mwenendo wa biashara.'
      : 'Director oversight, financial performance, and revenue mix.';
  String get hubCardExecMeta => isSwahili ? 'Mapato ya mwezi: TZS 86.4M' : 'TZS 86.4M monthly revenue';
  String get hubCardAssetsDesc => isSwahili
      ? 'Maombi ya vifaa, kutoa kazini, kupokea vilivyorudi, na kutengeneza vibovu.'
      : 'Requests, secure checkout, returns, and damage control.';
  String get hubCardAssetsMeta => isSwahili ? 'Vifaa 126 vimesajiliwa' : '126 assets registered';
  String get hubCardBarDesc => isSwahili
      ? 'Hesabu ya vinywaji vya baa, stoo kuu na kaunta. Kupima chupa na ripoti.'
      : 'Bar beverage stock, store transfers, bottle counts, and receipts.';
  String get hubCardBarMeta => isSwahili ? 'Hatua ya Pili (Inakuja)' : 'Phase 2 Workstream';
  String get hubCardInvoicesDesc => isSwahili
      ? 'Bili za wateja, ankara rasmi za kibiashara, na ufuatiliaji wa malipo.'
      : 'Client billing, official commercial invoices, and payments tracking.';
  String get hubCardInvoicesMeta => isSwahili ? 'Hatua ya Pili (Inakuja)' : 'Phase 2 Workstream';
  String get hubCardUsersDesc => isSwahili
      ? 'Akaunti za wafanyakazi, vyeo, nywila, na namba za siri (PIN).'
      : 'Staff accounts, roles, passwords, and security PINs.';
  String get hubCardUsersMeta => isSwahili ? 'Wafanyakazi 24 wapo kazini' : '24 active users';
  String get hubRecentActivityTitle => isSwahili ? 'Matendo Yako ya Hivi Karibuni' : 'Your Recent Activity';
  String get hubPrivateToYou => isSwahili ? 'Ni yako pekee' : 'Private to you';
  String get hubRecentActivitySub => isSwahili ? 'Kazi zilizofanywa na akaunti hii' : 'Actions performed using this account';
  String get hubActivityLoginTitle => isSwahili ? 'Umeingia salama kwenye mfumo' : 'Secure login completed';
  String get hubActivityLoginSub => isSwahili ? 'Mikocheni, Dar es Salaam' : 'Mikocheni, Dar es Salaam';
  String get hubActivityJustNow => isSwahili ? 'Sasa hivi' : 'Just now';
  String get hubActivityPrevTitle => isSwahili ? 'Ulitoka salama kwenye kikao kilichopita' : 'Previous session ended securely';
  String get hubActivityPrevSub => isSwahili ? 'Hakuna tatizo lolote la kiusalama' : 'No unresolved security alerts';
  String get hubActivityYesterday => isSwahili ? 'Jana' : 'Yesterday';
  String get hubAuthorizedWorkspaceBadge => isSwahili ? 'SEHEMU ILIYORUHUSIWA' : 'AUTHORIZED WORKSPACE';

  // Executive Dashboard Screen
  String get execEyebrow => isSwahili ? 'UONGOZI • TATHMINI YA BIASHARA' : 'EXECUTIVE OVERVIEW';
  String get execTitle => isSwahili ? 'Ripoti Kuu ya Mkurugenzi' : "Director's Dashboard";
  String get execSubtitle => isSwahili
      ? 'Mwenendo wa biashara, mapato, thamani ya vifaa na hatari kwa ujumla'
      : 'Real-time performance, asset health, and risk indicators';
  String get execPeriodLast30 => isSwahili ? 'Siku 30 zilizopita' : 'Last 30 days';
  String get execKpiAssetValue => isSwahili ? 'Thamani ya Vifaa Vyote' : 'Total Asset Value';
  String get execKpiAssetValueSub => isSwahili ? '+4.8% kulinganisha mwezi uliopita' : '+4.8% vs last month';
  String get execKpiRevenue => isSwahili ? 'Mapato ya Mwezi Huu' : 'Current Month Revenue';
  String get execKpiRevenueSub => isSwahili ? '+12.6% kulinganisha mwezi uliopita' : '+12.6% vs last month';
  String get execKpiUnpaidInvoices => isSwahili ? 'Bili Zisizolipwa' : 'Unpaid Invoices';
  String get execKpiUnpaidInvoicesSub => isSwahili ? 'Bili 8 • 3 zimechelewa' : '8 invoices • 3 overdue';
  String get execKpiStockVariance => isSwahili ? 'Tofauti ya Vinywaji / Upotevu' : 'Stock Variance / Losses';
  String get execKpiStockVarianceSub => isSwahili ? '-2.3% inahitaji ukaguzi' : '-2.3% requires review';
  String get execChartTitle => isSwahili ? 'Mauzo ya Baa vs Vinywaji Vilivyopo' : 'Bar Sales vs Physical Stock Variance';
  String get execChartSubtitle => isSwahili
      ? 'Kulinganisha chupa zilizouzwa kwenye mashine ya risiti (POS) na hesabu ya stoo'
      : 'Variance between POS register dispensations and physical bottle inventory';
  String get execRevenueMixTitle => isSwahili ? 'Chanzo cha Mapato kwa Makampuni' : 'Holding Revenue Contribution';
  String get execRevenueMixSubtitle => isSwahili ? 'Mchango wa kila kampuni kwenye mapato ya mwezi huu' : 'Monthly revenue share across all three companies';

  // Users & Access Screen
  String get usersEyebrow => isSwahili ? 'USIMAMIZI WA WAFANYAKAZI & ULINZI' : 'ENTERPRISE RBAC & IAM';
  String get usersTitle => isSwahili ? 'Wafanyakazi, Vyeo na Namba za Siri (PIN)' : 'Users, Security Policies & Identity Governance';
  String get usersSubtitle => isSwahili
      ? 'Kugawa majukumu, kuruhusu akaunti mpya, na kuweka namba za siri za ulinzi'
      : 'Multi-subsidiary scoping, zero-trust activation gates, and audit logs';
  String get btnAddEmployee => isSwahili ? 'Sajili Mfanyakazi Mpya' : 'Invite Staff Member';
  String get usersKpiCompanies => isSwahili ? 'Makampuni Yetu' : 'Holding Companies';
  String get usersKpiCompaniesSub => isSwahili ? 'Media, Lounge & Events' : 'Media, Lounge & Events';
  String get usersKpiPending => isSwahili ? 'Wanaosubiri Kuruhusiwa' : 'Pending Activations';
  String get usersKpiPendingSubNone => isSwahili ? 'Wafanyakazi wote wapo hai' : 'All staff active';
  String usersKpiPendingSubCount(int count) => isSwahili ? 'Watu $count wanasubiri idhini' : '$count awaiting approval';
  String get usersKpiActiveTokens => isSwahili ? 'Akaunti Zilizo Hai' : 'Active Staff Accounts';
  String get usersKpiActiveTokensSub => isSwahili ? 'Zinatumia namba za siri (PIN)' : 'Argon2id Digital Handshake';
  String get usersKpiLocked => isSwahili ? 'Akaunti Zilizofungwa' : 'Locked Accounts';
  String get usersKpiLockedSubNone => isSwahili ? 'Hakuna akaunti iliyofungwa' : 'Zero locked accounts';
  String get usersTabActive => isSwahili ? 'Wafanyakazi Hai' : 'Active Directory';
  String get usersTabPending => isSwahili ? 'Wanaosubiri Idhini' : 'Holding Queue';
  String get usersTabLocked => isSwahili ? 'Zilizofungwa' : 'Locked Accounts';
  String get usersTabAudit => isSwahili ? 'Kumbukumbu za Ulinzi' : 'Security Audit Log';

  // Settings Screen
  String get settingsEyebrow => isSwahili ? 'MIPANGILIO YA MFUMO' : 'SYSTEM CONFIGURATION';
  String get settingsTitle => isSwahili ? 'Mipangilio ya Kampuni & Ulinzi' : 'Organization & Security Settings';
  String get settingsSubtitle => isSwahili ? 'Taarifa za kampuni, sera za kuzuia hasara na ulinzi wa vifaa' : 'Company metadata, loss prevention policies, and audit configurations';
  String get settingsCardCompany => isSwahili ? 'Taarifa za Kampuni & Usajili' : 'Company Details & Legal Entity';
  String get settingsLabelOperatingCompany => isSwahili ? 'Jina la Biashara' : 'Operating Company';
  String get settingsLabelHQ => isSwahili ? 'Ofisi Kuu' : 'Physical Headquarters';
  String get settingsLabelTIN => isSwahili ? 'Namba ya Mlipa Kodi (TIN)' : 'Tax Identification (TIN)';
  String get settingsLabelVRN => isSwahili ? 'Namba ya VAT (VRN)' : 'VAT Registration Number';
  String get settingsLabelCurrency => isSwahili ? 'Sarafu Kuu' : 'Primary Operating Currency';
  String get settingsLabelContact => isSwahili ? 'Mawasiliano ya Kampuni' : 'Corporate Contact';
  String get settingsCardPolicies => isSwahili ? 'Sera za Ulinzi & Usimamizi wa Vifaa' : 'Security & Chain-of-Custody Policies';
  String get settingsPolicyDualPin => isSwahili ? 'Kutumia PIN Mbili Wakati wa Kutoa Vifaa' : 'Enforce Dual-PIN Equipment Sign-Off';
  String get settingsPolicyDualPinSub => isSwahili ? 'Mtoa vifaa wa stoo na anayechukua wote lazima waweke PIN' : 'Store Keeper + Employee must both enter PIN';
  String get settingsPolicyBarTicket => isSwahili ? 'Huruhusiwi Kutoa Kinywaji Bila Risiti' : 'Strict No Ticket No Pour Bar Protocol';
  String get settingsPolicyBarTicketSub => isSwahili ? 'Mhudumu wa baa hawezi kutoa kinywaji bila tiketi ya mashine ya risiti' : 'Bartenders cannot dispense drinks without POS ticket';
  String get settingsPolicyBlindAudit => isSwahili ? 'Ukaguzi wa Siri wa Vifaa Stoo' : 'Blind Physical Audits';
  String get settingsPolicyBlindAuditSub => isSwahili ? 'Mkaguzi haoni idadi iliyopo kwenye kompyuta hadi akamilishe kuhesabu kwa mkono' : 'Mask theoretical inventory figures from auditors until locked';
  String get settingsPolicyInvoicing => isSwahili ? 'Kuzuia Kufuta Risiti au Namba Kurukwa' : 'Immutable Sequential Invoicing';
  String get settingsPolicyInvoicingSub => isSwahili ? 'Huruhusiwi kufuta bili wala kuruka namba ya ankara' : 'Disallow invoice deletion and gaps in number sequences';
  String get settingsPolicyPinRotation => isSwahili ? 'Kubadili PIN Kila Baada ya Miezi 3' : '90-Day Staff PIN Rotation';
  String get settingsPolicyPinRotationSub => isSwahili ? 'Wafanyakazi wanatakiwa kubadili namba zao za siri mara kwa mara' : 'Require employees to rotate authorization PINs every quarter';

  // Coming Soon Screen
  String get comingSoonBadge => isSwahili ? 'INATENGENEZWA — ITAKUJA HIVI KARIBUNI' : 'PHASE 2 WORKSTREAM — COMING SOON';
  String get comingSoonFeaturesHeader => isSwahili ? 'MAMBO YANAYOKUJA KWENYE SEHEMU HII' : 'PLANNED CAPABILITIES IN ACTIVE DEVELOPMENT';
  String get btnBackToHub => isSwahili ? 'Rudi Ukurasa Mkuu' : 'Back to System Hub';

  // Login Screen
  String get loginBadge => isSwahili ? 'ULINZI WA MFUMO WA KAMPUNI' : 'SECURE ENTERPRISE CONTROL';
  String get loginHeroLine1 => isSwahili ? 'Mfumo mmoja.\nKila shughuli.\n' : 'One system.\nEvery operation.\n';
  String get loginHeroLine2 => isSwahili ? 'Usimamizi kamili.' : 'Fully accountable.';
  String get loginHeroSubtitle => isSwahili
      ? 'Vifaa, vinywaji vya baa, ankara za bili, na ukaguzi—vimeunganishwa sehemu moja salama.'
      : 'Assets, bar stock, invoicing, and audit controls—connected in one secure workspace.';
  String get loginTrustTitle => isSwahili ? 'Kila mtu na eneo lake la kazi' : 'Role-protected access';
  String get loginTrustSubtitle => isSwahili
      ? 'Kila hatua inayofanyika inarekodiwa jina la mtu, tarehe na saa kwa usalama wa uhakika.'
      : 'Every action is identified, timestamped, and permanently auditable.';
  String get loginWelcomeBack => isSwahili ? 'KARIBU TENA' : 'WELCOME BACK';
  String get loginTitle => isSwahili ? 'Ingia kwenye mfumo' : 'Sign in to your workspace';
  String get loginSubtitle => isSwahili ? 'Tumia barua pepe na nywila yako kuendelea.' : 'Use your email and password to continue.';
  String get loginEmailLabel => isSwahili ? 'Barua Pepe *' : 'Email Address *';
  String get loginEmailHint => isSwahili ? 'mfano: juma.ally@gmail.com' : 'e.g. juma.ally@gmail.com';
  String get loginPasswordLabel => isSwahili ? 'Nywila (Password) *' : 'Password *';
  String get loginPasswordHint => isSwahili ? 'Ingiza nywila ya akaunti yako' : 'Enter your account password';
  String get loginShow => isSwahili ? 'Onyesha' : 'Show';
  String get loginHide => isSwahili ? 'Ficha' : 'Hide';
  String get loginKeepSignedIn => isSwahili ? 'Nikumbuke kwenye kifaa hiki' : 'Keep me signed in';
  String get loginForgotPassword => isSwahili ? 'Umesahau nywila?' : 'Forgot password?';
  String get loginForgotMessage => isSwahili
      ? 'Wasiliana na Mkuu wa TEHAMA au Uongozi (Masaki HQ) kuweka upya nywila yako.'
      : 'Contact your System Administrator or IT Helpdesk (Masaki HQ) to reset credentials.';
  String get loginBtnSubmit => isSwahili ? 'Ingia Kwenye Mfumo' : 'Sign in to Workspace';
  String get loginBtnSelfRegister => isSwahili ? 'Kujisajili Mfanyakazi Mpya' : 'Staff Self-Registration';
  String get loginDemoHeader => isSwahili
      ? 'AKAUNTI ZA MAJARIBIO (DEMO MODE)'
      : 'DEMO QA ACCOUNTS (DEMO MODE)';
  String get loginPasswordNotice => isSwahili
      ? 'Nywila inatakiwa kuwa na herufi 8+, kubwa na ndogo, namba na alama.'
      : 'Enterprise IAM: Passwords require 8+ chars, upper, lower, number & symbol.';

  // Google SSO & Terminal PIN Modernized Strings
  String get loginGoogleBtn => isSwahili ? 'Endelea na Google' : 'Continue with Google';
  String get loginTerminalBtn => isSwahili ? 'Mashine ya Kazini / Badilisha Shift (PIN)' : 'Workstation PIN / Shift Quick Switch';
  String get loginOrDivider => isSwahili ? 'au ingia kwa mashine ya pamoja' : 'or shared workstation access';
  String get loginEmergencyPassword => isSwahili ? 'Kuingia kwa Nywila ya Dharura (Admin)' : 'Emergency Local Password Sign-In';
  String get loginSetPinTitle => isSwahili ? 'Tengeneza PIN Yako ya Usalama' : 'Create 4-Digit Security PIN';
  String get loginSetPinSubtitle => isSwahili
      ? 'Inatumika kusaini vifaa stoo, vinywaji baa, na idhini za haraka.'
      : 'Used for fast in-person signing of gear checkouts, bar stock, and approvals.';
  String get loginTerminalHeader => isSwahili ? 'Kuingia kwa PIN kwenye Mashine' : 'Workstation Terminal Access';
  String get loginTerminalDesc => isSwahili
      ? 'Weka Namba ya Mfanyakazi (k.m. 1004) na PIN yako ya tarakimu 4.'
      : 'Enter your Employee Code (e.g. 1004) and 4-digit Security PIN.';

  // Screen Tabs (Asset Management)
  String get tabAllItems => isSwahili ? 'Orodha ya Vifaa' : 'All Equipment';
  String get tabRegisterNew => isSwahili ? 'Sajili Kifaa Kipya' : 'Register New Item';
  String get tabDispatch => isSwahili ? 'Kutoa Vifaa Kazini' : 'Take Out Equipment';
  String get tabReturn => isSwahili ? 'Kupokea Vifaa Vilivyorudi' : 'Bring Back Equipment';
  String get tabRepairs => isSwahili ? 'Vifaa Vibovu / Fundi' : 'Broken Items / Fundi';
  String get tabPrintSticker => isSwahili ? 'Chapa Stika ya Kifaa' : 'Print Item Sticker';
  String get tabItemsSummary => isSwahili ? 'Hesabu ya Vifaa' : 'Company Items Summary';
  String get tabMyItems => isSwahili ? 'Vifaa Nilivyonavyo' : 'Items With Me';

  // Eyebrows
  String get eyebrowOwner => isSwahili
      ? 'MAGIQUE GROUP • USIMAMIZI WA VIFAA NA THAMANI YAKE'
      : 'MAGIQUE GROUP • ALL COMPANY ASSETS & VALUE';
  String get eyebrowStore => isSwahili
      ? 'STOO YA VIFAA • KUTOA NA KUPOKEA VIFAA'
      : 'EQUIPMENT STORE • DISPATCH & RETURNS';
  String get eyebrowHead => isSwahili
      ? 'IDARA • MAOMBI NA UTHIBITISHO WA VIFAA'
      : 'DEPARTMENT • EQUIPMENT BOOKINGS & APPROVALS';
  String get eyebrowEmployee => isSwahili
      ? 'MFANYAKAZI • VIFAA NILIVYONAVYO MKONONI'
      : 'STAFF MEMBER • EQUIPMENT CURRENTLY IN HAND';
  String get eyebrowAuditor => isSwahili
      ? 'UKAGUZI • KUHAKIKI VIFAA VYOTE VILIPO'
      : 'STORE AUDIT • PHYSICAL CHECK & VERIFICATION';
  String get eyebrowDefault => isSwahili
      ? 'MAGIQUE GROUP • USIMAMIZI WA VIFAA'
      : 'MAGIQUE GROUP • EQUIPMENT MANAGEMENT';

  // Screen Titles
  String get titleOwner => isSwahili
      ? 'Hesabu na Thamani ya Vifaa Vyote'
      : 'Summary & Value of All Equipment';
  String get titleStore => isSwahili
      ? 'Kutoa, Kupokea na Kutengeneza Vifaa'
      : 'Store Dispatch, Returns & Repairs';
  String get titleHead => isSwahili
      ? 'Maombi na Idhini ya Vifaa vya Kazi'
      : 'Equipment Requests & Team Approvals';
  String get titleEmployee => isSwahili
      ? 'Vifaa Nilivyokabidhiwa Mimi'
      : 'Equipment Assigned to Me';
  String get titleAuditor => isSwahili
      ? 'Ukaguzi na Uhakiki wa Vifaa'
      : 'Physical Equipment Verification';
  String get titleDefault => isSwahili
      ? 'Usimamizi wa Vifaa vya Kampuni'
      : 'Company Equipment Ledger';

  // Screen Subtitles
  String get subtitleOwner => isSwahili
      ? 'Thamani ya vifaa vya Magique Studios, Lounge, na Events. Vifaa vilivyopo kazini, stoo, na vile vinavyotengenezwa.'
      : 'Total value across Magique Studios, Lounge, and Events. Shows equipment in store, out on jobs, and in repair.';
  String get subtitleStore => isSwahili
      ? 'Sajili vifaa vipya kwa urahisi, toa vifaa vya kwenda kazini, pokea vilivyorudi, na peleka vibovu kwa fundi.'
      : 'Quickly register new equipment, transfer items to projects, receive returned items, and send broken items to fundi.';
  String get subtitleHead => isSwahili
      ? 'Kagua na kubali au kukataa maombi ya vifaa yaliyotumwa na wafanyakazi wa timu yako.'
      : 'Review and approve or reject equipment requests submitted by members of your team.';
  String get subtitleEmployee => isSwahili
      ? 'Orodha ya vifaa ulivyokabidhiwa na stoo kwa ajili ya kazi. Hakikisha vinarudi salama.'
      : 'List of equipment issued to you by the store for work. Please ensure everything returns safely.';
  String get subtitleDefault => isSwahili
      ? 'Kufuatilia vifaa vyote, kusoma barcode na QR code, na kujua nani anacho chombo kipi.'
      : 'Track company equipment, scan barcodes and QR codes, and see who has what.';

  // Quick Register Tab
  String get registerTitle => isSwahili ? 'Sajili Kifaa Kipya Stoo' : 'Register New Equipment in Store';
  String get registerSubtitle => isSwahili
      ? 'Ingiza kifaa kipya stoo kwa haraka, mfano kompyuta, kamera, spika, nyaya au meza.'
      : 'Quickly add new equipment to store: computers, cameras, audio equipment, cables, or furniture.';
  String get chipSerialized => isSwahili ? 'Kina Namba Yake (Kamera, Mixer)' : 'Has Serial Number (Camera, Mixer)';
  String get chipBulk => isSwahili ? 'Vya Jumla (Nyaya, Stendi)' : 'Bulk Items (Cables, Stands)';
  String get fieldEquipmentName => isSwahili ? 'Jina la Kifaa' : 'Equipment Name';
  String get hintEquipmentName => isSwahili
      ? 'Mfano: Kamera ya Sony FX6 au Nyaya za Sauti 10m'
      : 'e.g. Sony FX6 Camera, 10m Audio XLR Cables';
  String get fieldCategory => isSwahili ? 'Aina ya Kifaa' : 'Category';
  String get fieldQuantity => isSwahili ? 'Idadi ya Vifaa' : 'Quantity';
  String get fieldSerialNumber => isSwahili ? 'Namba ya Kifaa (Serial #)' : 'Serial Number (S/N)';
  String get fieldBatchCode => isSwahili ? 'Namba ya Kundi (Batch Code)' : 'Batch Code (Optional)';
  String get fieldValueTzs => isSwahili ? 'Thamani ya Kifaa (TZS)' : 'Item Value (TZS)';
  String get fieldStorageRack => isSwahili ? 'Mahali Kinapowekwa Stoo (Rafu / Sanduku)' : 'Storage Shelf / Trunk Box';
  String get hintStorageRack => isSwahili
      ? 'Mfano: Rafu A-1, Sanduku la Nyaya #2, Stoo ya Masaki'
      : 'e.g. Shelf A-1, Cable Box #2, Masaki Store';
  String btnRegisterItem(String tag) => isSwahili
      ? 'Hifadhi Kifaa (Stika: $tag)'
      : 'Save Item (Tag: $tag)';
  String btnRegisterGear(String tag) => btnRegisterItem(tag);
  String get previewStickerTitle => isSwahili ? 'Mfano wa Stika ya Kifaa' : 'Physical Sticker Preview';
  String get previewStickerSubtitle => isSwahili
      ? 'Hivi ndivyo stika itakavyoonekana ikichapishwa kwa ajili ya kubandika kwenye kifaa.'
      : 'This is how the thermal label sticker will look when printed and placed on the equipment.';

  // Dispatch Tab
  String get dispatchTitle => isSwahili ? 'Kutoa Vifaa Kwenda Kazini / Kwenye Tukio' : 'Issue Equipment for Work or Event';
  String get dispatchSubtitle => isSwahili
      ? 'Mpe dereva au fundi vifaa anavyohitaji kwa ajili ya kazi, kisha wote wawili mthibitishe kwa PIN.'
      : 'Issue equipment to a driver or technician for an event or shoot, then confirm with security PIN.';
  String get fieldJobName => isSwahili ? 'Jina la Kazi au Shughuli' : 'Event or Job Name';
  String get hintJobName => isSwahili
      ? 'Mfano: Harusi Masaki, Shoo ya Muziki, Mkutano'
      : 'e.g. Masaki Wedding, Live Music Show, Corporate Shoot';
  String get fieldSelectAsset => isSwahili ? 'Chagua Kifaa Kinachotoka Stoo' : 'Select Equipment to Take Out';
  String get fieldQuantityToLoad => isSwahili ? 'Idadi ya Vifaa' : 'Quantity to Take Out';
  String get fieldCustodian => isSwahili ? 'Mtu Anayechukua Vifaa (Dereva au Fundi)' : 'Person Taking the Equipment (Driver or Tech)';
  String get btnDispatchWithPin => isSwahili ? 'Thibitisha na Toa Vifaa (Weka PIN)' : 'Confirm & Issue Equipment (Enter PIN)';
  String get activeDispatchesTitle => isSwahili ? 'Vifaa Vilivyopo Kazini Hivi Sasa' : 'Equipment Currently Out on Jobs';
  String get activeDispatchesSubtitle => isSwahili
      ? 'Orodha ya vifaa vilivyotolewa stoo na bado havijarudishwa.'
      : 'List of equipment issued from store that has not yet been returned.';
  String get emptyDispatches => isSwahili
      ? 'Vifaa vyote vipo salama stoo. Hakuna kifaa kilichotoka.'
      : 'All equipment is safely in store. No items are currently out.';
  String get btnReturnShort => isSwahili ? 'Rudisha' : 'Return';

  // PIN Dialog
  String get pinDialogTitle => isSwahili ? 'Uthibitisho wa Kutoa Vifaa (Weka PIN)' : 'Equipment Handover Confirmation (Enter PIN)';
  String get pinDialogSubtitle => isSwahili
      ? 'Mtoa vifaa na mbeba vifaa wote wawili wanatakiwa kuthibitisha kwa PIN zao'
      : 'Both storekeeper and recipient must enter their PINs to confirm handover';
  String get pinLabelStoreKeeper => isSwahili ? 'Namba ya Siri (PIN) ya Mtoa Vifaa wa Stoo' : 'Storekeeper 4-Digit Security PIN';
  String pinLabelRecipient(String name) => isSwahili ? 'Namba ya Siri (PIN) ya Mpokeaji ($name)' : '$name (Recipient) 4-Digit PIN';
  String get btnConfirmDispatch => isSwahili ? 'Thibitisha Kutoa Kifaa' : 'Confirm & Issue Equipment';
  String get btnCancel => isSwahili ? 'Ghairi (Acha)' : 'Cancel';
  String get pinInvalidMsg => isSwahili ? 'PIN si sahihi. (PIN ya majaribio ni 1234).' : 'Invalid PIN. (Default demo PIN is 1234).';

  // Return Check-In Tab
  String get returnTitle => isSwahili ? 'Kupokea Vifaa Vilivyorudi Stoo' : 'Receive Returned Equipment in Store';
  String get returnSubtitle => isSwahili
      ? 'Kagua vifaa vinavyorudi kutoka kazini. Kama kimeharibika au kuvunjika, weka alama kipelekwe kwa fundi.'
      : 'Inspect equipment returning from jobs. If broken or damaged, flag it to be sent to a fundi.';
  String get fieldSelectReturnAsset => isSwahili ? 'Chagua Kifaa Kinachorudishwa' : 'Select Equipment Being Returned';
  String get fieldQtyReturned => isSwahili ? 'Idadi ya Vifaa Vilivyorudi (Vipande)' : 'Quantity Returned (Pieces)';
  String get switchDamaged => isSwahili ? 'Kifaa Kimeharibika / Kimevunjika?' : 'Is Equipment Broken or Damaged?';
  String get switchDamagedSubtitle => isSwahili
      ? 'Kikiwa kibovu kitapelekwa kwa fundi kutengenezwa. Malipo ya fundi yatawekwa baadaye risiti ikija.'
      : 'Broken items will be queued for repair. Fundi payment is recorded later when invoice arrives.';
  String get fieldDamageNotes => isSwahili ? 'Maelezo ya Uharibifu (Kimeharibika vipi?)' : 'Damage Description (What is broken?)';
  String get hintDamageNotes => isSwahili
      ? 'Mfano: Lenzi imekwaruzika, waya umekatika, hakina sauti...'
      : 'e.g. Scratched lens, broken cable pin, no audio output...';
  String get btnRouteToRepair => isSwahili ? 'Peleka Kifaa kwa Fundi' : 'Send Item to Fundi / Repair';
  String get btnCompleteCleanReturn => isSwahili ? 'Kamilisha Kupokea Kifaa Salama' : 'Confirm Safe Return to Store';
  String get outOfStoreTitle => isSwahili ? 'Vifaa Vilivyopo Nje ya Stoo Hivi Sasa' : 'Equipment Currently Out of Store';
  String get outOfStoreSubtitle => isSwahili ? 'Vifaa vinavyosubiriwa kurudishwa na kukaguliwa stoo.' : 'Items waiting to be checked in and inspected.';
  String get allItemsAccounted => isSwahili ? 'Vifaa vyote vimerudi salama stoo.' : 'All equipment has returned safely to store.';
  String get btnSelectThis => isSwahili ? 'Chagua Hiki' : 'Select';

  // Workshop & Repairs Tab
  String get workshopTitle => isSwahili ? 'Kurekebisha Vifaa Vibovu & Malipo ya Fundi' : 'Broken Equipment & Fundi Payment';
  String get workshopSubtitle => isSwahili
      ? 'Ingiza gharama halisi na risiti kutoka kwa fundi. Kifaa kikirudishwa kitakuwa kizima stoo.'
      : 'Enter actual repair cost and receipt from fundi. Item will be restored to store as good and ready.';
  String get fieldSelectDamagedAsset => isSwahili ? 'Chagua Kifaa Kilichopo kwa Fundi' : 'Select Broken Equipment in Repair';
  String get fieldRepairCost => isSwahili ? 'Gharama ya Fundi (TZS)' : 'Actual Repair Cost (TZS)';
  String get fieldReceiptNo => isSwahili ? 'Namba ya Risiti ya Fundi' : 'Fundi Receipt / Invoice #';
  String get hintReceiptNo => isSwahili ? 'Mfano: RISITI-FUNDI-44, INV-DAR-8842' : 'e.g. RECEIPT-FUNDI-44, INV-DAR-8842';
  String get fieldWorkDone => isSwahili ? 'Kazi Aliyofanya Fundi' : 'Work Done by Fundi';
  String get hintWorkDone => isSwahili
      ? 'Mfano: Lenzi imesafishwa na kurudishwa sawa, waya mpya umewekwa'
      : 'e.g. Cleaned lens, replaced cable connector, tested fine';
  String get btnSettleRepair => isSwahili ? 'Thibitisha Malipo & Rudisha Kifaa Stoo' : 'Confirm Payment & Return Item to Store';
  String get repairsQueueTitle => isSwahili ? 'Orodha ya Vifaa Vilivyopo kwa Fundi' : 'Equipment Currently in Repair';
  String get repairsQueueSubtitle => isSwahili ? 'Vifaa vilivyoharibika vinavyosubiri kutengenezwa au kulipiwa.' : 'Broken items awaiting repair or receipt payment.';
  String get zeroRepairsMsg => isSwahili ? 'Hakuna kifaa kibovu kwa sasa. Vifaa vyote ni vizima!' : 'Zero broken items. 100% of equipment is operational!';
  String get btnPayFundi => isSwahili ? 'Lipa Fundi' : 'Pay Fundi';
  String settleSuccessMsg(String invoice) => isSwahili
      ? 'Malipo ya fundi ($invoice) yamethibitishwa. Kifaa kimerudishwa stoo kikiwa kizima!'
      : 'Fundi payment ($invoice) recorded. Item restored to store as available!';

  // Holding Portfolio Tab
  String get kpiTotalValue => isSwahili ? 'Thamani ya Vifaa Vyote' : 'Total Equipment Value';
  String get kpiTotalValueSub => isSwahili ? 'Jumla ya makampuni yote' : 'Across all company units';
  String get kpiTotalCount => isSwahili ? 'Jumla ya Vifaa Stoo' : 'Total Equipment Count';
  String get kpiTotalCountSub => isSwahili ? 'Vifaa vyote vinavyofuatiliwa' : 'All tracked equipment';
  String get kpiInField => isSwahili ? 'Vifaa Vilivyopo Kazini' : 'Equipment Out on Jobs';
  String get kpiInFieldSub => isSwahili ? 'Kwenye miradi, matukio & wafanyakazi' : 'Projects, events & staff custody';
  String get kpiInRepair => isSwahili ? 'Vifaa Vilivyopo kwa Fundi' : 'Equipment in Repair';
  String get kpiInRepairSubAlert => isSwahili ? 'Vibovu vinavyotengenezwa' : 'Broken items in repair';
  String get kpiInRepairSubOk => isSwahili ? 'Vifaa vyote ni vizima' : 'All items operational';
  String get subsidiariesTitle => isSwahili ? 'Mgawanyo wa Vifaa Kwenye Kampuni Zetu' : 'Equipment by Company Unit';

  // My Items Screen
  String myItemsTitle(String name) => isSwahili ? 'Vifaa Nilivyonavyo ($name)' : 'Items in My Custody ($name)';
  String myGearTitle(String name) => myItemsTitle(name);
  String get myItemsSubtitle => isSwahili
      ? 'Vifaa hivi ulikabidhiwa na stoo kwa ajili ya kazi yako. Unawajibika kuvitunza hadi utakapovirudisha stoo.'
      : 'Items issued to you by the store. You are responsible for proper care until returned to store.';
  String get myGearSubtitle => myItemsSubtitle;
  String get myItemsEmpty => isSwahili ? 'Huna kifaa chochote ulichokabidhiwa kwa sasa.' : 'You have no items checked out right now.';
  String get myGearEmpty => myItemsEmpty;

  // Value Breakdown Criteria
  String get valueBreakdownTitle => isSwahili ? 'Mchanganuo wa Thamani ya Kifaa' : 'Asset Valuation Breakdown';
  String get valueBreakdownSubtitle => isSwahili
      ? 'Vigezo halisi vilivyotumika kukokotoa thamani hii ya sasa.'
      : 'Transparent criteria used to calculate current book value.';
  String get originalCostLabel => isSwahili ? 'Gharama Halisi ya Kununua' : 'Original Purchase Cost';
  String get purchaseDateLabel => isSwahili ? 'Tarehe Iliyonunuliwa' : 'Purchase Date';
  String get usefulLifeLabel => isSwahili ? 'Muda wa Kufanya Kazi' : 'Useful Lifespan';
  String get monthlyWearLabel => isSwahili ? 'Uchakavu kwa Mwezi' : 'Monthly Wear / Depreciation';
  String get currentBookValueLabel => isSwahili ? 'Thamani Halisi ya Sasa' : 'Current Book Value';
  String get valueFormulaExpl => isSwahili
      ? 'Mfumo: Thamani ya Sasa = Gharama ya Kununua - (Uchakavu kwa Mwezi × Miezi Iliyotumika).'
      : 'Formula: Current Value = Original Cost - (Monthly Wear × Months in Service).';

  // Industrial Label Tab
  String get stickerStudioTitle => isSwahili ? 'Kutengeneza & Kuchapa Stika za Vifaa' : 'Create & Print Equipment Stickers';
  String get stickerStudioSubtitle => isSwahili
      ? 'Stika zenye Barcode na QR Code kwa ajili ya kubandika kwenye kamera, spika, nyaya na sanduku la vifaa.'
      : 'Stickers with Barcodes and QR Codes to place on cameras, speakers, cables, and cases.';
  String get selectAssetForSticker => isSwahili ? 'CHAGUA KIFAA NA UKUBWA WA STIKA' : 'SELECT EQUIPMENT & STICKER SIZE';
  String get fieldTargetAsset => isSwahili ? 'Kifaa cha Kuchapia Stika' : 'Equipment to Print Sticker For';
  String get btnPrintStickerDirect => isSwahili ? 'Chapa Stika (Print)' : 'Print Sticker';
  String get btnZplCode => isSwahili ? 'Kodi ya ZPL (Zebra)' : 'Zebra ZPL Code';
  String get btnTsplCode => isSwahili ? 'Kodi ya TSPL (Xprinter)' : 'Xprinter TSPL Code';

  // Asset Master Tab & Table
  String get searchGunHint => isSwahili
      ? 'Scan barcode, scan QR code, au andika namba ya stika (mfano: MQ-0001, MQ-CBL-01)...'
      : 'Scan barcode, scan QR code, or type sticker tag (e.g. MQ-0001, MQ-CBL-01)...';
  String get btnScanCamera => isSwahili ? 'Scan kwa Kamera' : 'Scan with Camera';
  String get allCompaniesChip => isSwahili ? 'Kampuni Zote' : 'All Companies';
  String itemsActiveInStore(int count) => isSwahili ? 'Vifaa $count Vipo Stoo Hivi Sasa' : '$count Items Active in Store';
  String get btnBatchPrint => isSwahili ? 'Chapa Stika Nyingi Pamoja' : 'Batch Print Stickers';
  String get tooltipCardView => isSwahili ? 'Mtazamo wa Kadi (Card View)' : 'Card View';
  String get tooltipTableView => isSwahili ? 'Mtazamo wa Jedwali (Table View)' : 'Table View';

  // Table Columns
  String get colTag => isSwahili ? 'NAMBA YA STIKA' : 'TAG / STICKER';
  String get colName => isSwahili ? 'JINA LA KIFAA' : 'EQUIPMENT NAME';
  String get colCategory => isSwahili ? 'AINA' : 'CATEGORY';
  String get colValue => isSwahili ? 'THAMANI (TZS)' : 'VALUE (TZS)';
  String get colStatus => isSwahili ? 'HALI YAKE' : 'STATUS';
  String get colAvailable => isSwahili ? 'ZILIZOPO STOO' : 'AVAILABLE IN STORE';
  String get colCustodian => isSwahili ? 'NANI ANACHO' : 'WHO HAS IT';
  String get colActions => isSwahili ? 'VITENDO' : 'ACTIONS';
  String get inStoreStatus => isSwahili ? 'Kipo Stoo' : 'In Store';
  String get bulkItemBadge => isSwahili ? 'Vifaa vya Jumla' : 'Bulk Items';

  // Card Tooltips
  String get tooltipAudit => isSwahili ? 'Historia ya Kifaa' : 'Item History';
  String get tooltipPrint => isSwahili ? 'Chapa Stika ya Kifaa' : 'Print Sticker';
  String get tooltipQuickDispatch => isSwahili ? 'Toa Kifaa Kazini' : 'Issue to Job';
  String custodianPrefix(String name) => isSwahili ? 'Yupo naye: $name' : 'With: $name';
  String get repairPendingNote => isSwahili ? 'Kinangoja kupelekwa kwa fundi' : 'Awaiting fundi assessment';

  // Audit Dialog
  String auditDialogTitle(String tag) => isSwahili ? 'Historia ya Kifaa: $tag' : 'Equipment History: $tag';
  String get auditBarcodeLabel => isSwahili ? 'BARCODE YA KIFAA' : 'EQUIPMENT BARCODE';
  String get auditCurrentStatusLabel => isSwahili ? 'HALI YA SASA' : 'CURRENT STATUS';
  String get auditTimelineHeader => isSwahili ? 'MZUNGUKO WA KIFAA (HISTORIA)' : 'EQUIPMENT MOVEMENT HISTORY';
  String get btnClose => isSwahili ? 'Funga' : 'Close';

  // Optical Scanner
  String get scannerTitle => isSwahili ? 'Scan Barcode au QR Code ya Kifaa' : 'Scan Barcode or QR Code';
  String get scannerSubtitle => isSwahili
      ? 'Elekeza kamera au tumia bunduki ya laser kusoma stika ya kifaa'
      : 'Point camera or use laser scanner to read equipment sticker';
  String get scannerAlignHint => isSwahili ? 'WEKA STIKA YA KIFAA HAPA KATIKATI' : 'CENTER STICKER IN THE FRAME';
  String get scannerDemoPrompt => isSwahili
      ? 'BONYEZA MFANO WA STIKA HAPA CHINI KUJARIBU:'
      : 'CLICK A SAMPLE STICKER BELOW TO TEST:';
  String get btnSelectThisAsset => isSwahili ? 'Chagua Kifaa Hiki' : 'Select This Item';

  // Batch Print Dialog
  String batchPrintTitle(int count) => isSwahili ? 'Chapa Stika Nyingi Pamoja (Vifaa $count)' : 'Batch Print Stickers ($count Items)';
  String get batchPrintSubtitle => isSwahili
      ? 'Chagua ukubwa wa stika unazotaka kuchapa kwa pamoja kwenye mashine ya printer ya Zebra au Xprinter:'
      : 'Select sticker size to print together on Zebra or Xprinter machines:';
  String get stickerSizeLabel => isSwahili ? 'UKUBWA WA STIKA' : 'STICKER SIZE';
  String batchPrintNotice(int count) => isSwahili
      ? 'Zitachapishwa stika $count mfululizo. Kila moja ikiwa na Barcode na QR code yake inayoweza kusomeka kwa scanner au simu.'
      : 'Will print $count consecutive stickers. Each with its own unique Barcode and QR code scannable by phone or laser.';
  String get btnDownloadZpl => isSwahili ? 'Pakua Faili la ZPL' : 'Download ZPL File';
  String get btnPrintAll => isSwahili ? 'Chapa Stika Zote' : 'Print All Stickers';

  // Multi-Company & Permission Matrix Strings
  String get allCompaniesHolding => isSwahili ? 'Makampuni Yote (Holding)' : 'All Companies (Holding)';
  String get selectCompanyView => isSwahili ? 'Chagua Kampuni' : 'Select Company View';
  String get btnRegisterNewCompany => isSwahili ? 'Sajili Kampuni Mpya' : 'Register New Company';
  String get dialogNewCompanyTitle => isSwahili ? 'Sajili Kampuni / Idara Mpya' : 'Register New Company / Subsidiary';
  String get dialogNewCompanySubtitle => isSwahili
      ? 'Ingiza taarifa za kisheria, anwani na ofisi kuu ya kampuni mpya chini ya Magique Group.'
      : 'Enter legal registration, headquarters location, and details for the new subsidiary.';
  String get fieldCompanyName => isSwahili ? 'Jina la Kampuni *' : 'Company Name *';
  String get hintCompanyName => isSwahili ? 'mfano: Magique Logistics Ltd' : 'e.g. Magique Logistics Ltd';
  String get fieldCompanyCode => isSwahili ? 'Kifupi cha Kampuni (Code) *' : 'Company Code *';
  String get hintCompanyCode => isSwahili ? 'mfano: MQ-LOG' : 'e.g. MQ-LOG';
  String get fieldBusinessType => isSwahili ? 'Aina ya Biashara *' : 'Business Type *';
  String get hintBusinessType => isSwahili ? 'mfano: Usafirishaji, Media, Hoteli' : 'e.g. Logistics, Media, Hospitality';
  String get fieldOfficeLocation => isSwahili ? 'Mahali Ilipo Ofisi Kuu *' : 'Headquarters Location *';
  String get hintOfficeLocation => isSwahili ? 'mfano: Mikocheni, Dar es Salaam' : 'e.g. Mikocheni, Dar es Salaam';
  String get fieldTin => isSwahili ? 'Namba ya TIN (Hiari)' : 'TIN Number (Optional)';
  String get fieldVrn => isSwahili ? 'Namba ya VRN (Hiari)' : 'VRN Number (Optional)';
  String get btnSaveCompany => isSwahili ? 'Hifadhi Kampuni Mpya' : 'Save New Company';

  // Permission Matrix Modal Strings
  String permissionsForStaff(String name) => isSwahili ? 'Haki & Uwezo wa: $name' : 'Permissions & Capabilities: $name';
  String get permissionModalSubtitle => isSwahili
      ? 'Chagua (Tick) au ondoa (Untick) uwezo wa mfanyakazi huyu kufanya kazi mbalimbali kwenye mfumo.'
      : 'Tick or untick specific permissions to control exactly what this staff member can see and do.';
  String get groupAssetPermissions => isSwahili ? '1. USIMAMIZI WA VIFAA' : '1. ASSET MANAGEMENT';
  String get groupExecutivePermissions => isSwahili ? '2. UONGOZI & MAKAMPUNI' : '2. EXECUTIVE & SUBSIDIARIES';
  String get groupUserPermissions => isSwahili ? '3. WAFANYAKAZI & ULINZI WA MFUMO' : '3. USERS & SECURITY IAM';
  String get groupOpsPermissions => isSwahili ? '4. UENDESHAJI, BILI & MIPANGILIO' : '4. OPERATIONS & SETTINGS';
  String get btnSavePermissions => isSwahili ? 'Hifadhi Mabadiliko ya Haki' : 'Save Permissions';

  // Capability Labels
  String capabilityLabel(UserCapability cap) {
    switch (cap) {
      case UserCapability.viewAssets:
        return isSwahili ? 'Kuona orodha ya vifaa vyote' : 'View equipment list';
      case UserCapability.createAssets:
        return isSwahili ? 'Kusajili kifaa kipya stoo' : 'Register new equipment';
      case UserCapability.editAssets:
        return isSwahili ? 'Kuhariri maelezo ya vifaa' : 'Edit equipment details';
      case UserCapability.deleteAssets:
        return isSwahili ? 'Kufuta kifaa kwenye mfumo' : 'Delete equipment record';
      case UserCapability.dispatchAssets:
        return isSwahili ? 'Kutoa vifaa kwenda kazini (Enter PIN)' : 'Dispatch equipment to jobs (PIN)';
      case UserCapability.checkInAssets:
        return isSwahili ? 'Kupokea vifaa vilivyorudi stoo' : 'Check in returned equipment';
      case UserCapability.sendToRepair:
        return isSwahili ? 'Kupeleka vifaa vibovu kwa fundi' : 'Flag and queue for repair';
      case UserCapability.settleRepairPayment:
        return isSwahili ? 'Kuidhinisha na kulipa risiti ya fundi' : 'Settle fundi repair invoice';
      case UserCapability.printLabels:
        return isSwahili ? 'Kuchapa stika za barcode na QR' : 'Print barcode & QR stickers';
      case UserCapability.viewAssetFinancials:
        return isSwahili ? 'Kuona thamani ya fedha za vifaa' : 'View financial asset value';
      case UserCapability.viewExecutiveDashboard:
        return isSwahili ? 'Kuona ripoti za mkurugenzi na mapato' : 'View executive performance & revenue';
      case UserCapability.switchCompanyView:
        return isSwahili ? 'Kubadili mtazamo wa makampuni' : 'Switch company view';
      case UserCapability.registerNewCompany:
        return isSwahili ? 'Kusajili kampuni mpya' : 'Register new subsidiary';
      case UserCapability.viewStaffList:
        return isSwahili ? 'Kuona orodha ya wafanyakazi' : 'View staff directory';
      case UserCapability.provisionStaff:
        return isSwahili ? 'Kusajili mfanyakazi mpya' : 'Provision new employee';
      case UserCapability.activateStaff:
        return isSwahili ? 'Kuruhusu akaunti zilizojisajili' : 'Activate self-registered staff';
      case UserCapability.lockUnlockStaff:
        return isSwahili ? 'Kufunga au kufungua akaunti ya mfanyakazi' : 'Lock / Unlock employee account';
      case UserCapability.modifyPermissions:
        return isSwahili ? 'Kubadili haki (Tick/Untick)' : 'Modify staff permissions';
      case UserCapability.viewSecurityAuditLogs:
        return isSwahili ? 'Kukagua kumbukumbu za ulinzi (Audit logs)' : 'Inspect security audit logs';
      case UserCapability.accessBarInventory:
        return isSwahili ? 'Kuingia kwenye moduli ya baa' : 'Access bar stock module';
      case UserCapability.accessInvoicing:
        return isSwahili ? 'Kuingia kwenye ankara na bili za wateja' : 'Access client invoices & billing';
      case UserCapability.modifyCompanySettings:
        return isSwahili ? 'Kubadili sera na mipangilio ya kampuni' : 'Modify company settings & policies';
    }
  }

  // Universal Asset Class Labels
  String assetClassLabel(AssetClass assetClass) {
    switch (assetClass) {
      case AssetClass.all:
        return isSwahili ? 'Vifaa Vyote' : 'All Asset Classes';
      case AssetClass.mediaAndProduction:
        return isSwahili ? 'Media & Uzalishaji' : 'Media & Production';
      case AssetClass.itAndOffice:
        return isSwahili ? 'TEHAMA & Ofisi' : 'IT & Hardware';
      case AssetClass.hospitalityAndMachinery:
        return isSwahili ? 'Mitambo & Baa' : 'Machinery & Lounge';
      case AssetClass.vehiclesAndFleet:
        return isSwahili ? 'Magari & Usafiri' : 'Vehicles & Fleet';
      case AssetClass.bulkAndConsumables:
        return isSwahili ? 'Vya Jumla (Bulk)' : 'Bulk & Cables';
    }
  }

  // Dynamic Class Form Labels
  String get fieldAssetClass => isSwahili ? 'Aina Kuu ya Rasilimali (Asset Class) *' : 'Universal Asset Class *';
  String get fieldPlateNumber => isSwahili ? 'Namba ya Usajili wa Gari (Plate No.)' : 'Vehicle Registration Plate';
  String get hintPlateNumber => isSwahili ? 'mfano: T 482 DXC' : 'e.g. T 482 DXC';
  String get fieldMileageKm => isSwahili ? 'Kilomita za Sasa (Mileage Km)' : 'Current Mileage (Km)';
  String get fieldProcessor => isSwahili ? 'Aina ya Processor / CPU' : 'Processor / Chip (CPU)';
  String get hintProcessor => isSwahili ? 'mfano: Apple M3 Max au Intel Core i7' : 'e.g. Apple M3 Max or Intel Core i7';
  String get fieldRamGb => isSwahili ? 'Ukubwa wa RAM (GB)' : 'RAM Capacity (GB)';
  String get fieldStorageSsd => isSwahili ? 'Ukubwa wa Diski (SSD)' : 'Storage Capacity (SSD)';
  String get hintStorageSsd => isSwahili ? 'mfano: 512GB SSD au 1TB' : 'e.g. 512GB SSD or 1TB';
  String get fieldVoltage => isSwahili ? 'Nguvu ya Umeme (Voltage / Phase)' : 'Power Rating (Voltage/Phase)';
  String get hintVoltage => isSwahili ? 'mfano: 240V / 50Hz Single Phase' : 'e.g. 240V / 50Hz Single Phase';
  String get fieldRefrigerant => isSwahili ? 'Aina ya Gesi ya Jokofu' : 'Refrigerant Gas Type';
  String get hintRefrigerant => isSwahili ? 'mfano: R134a au R404A' : 'e.g. R134a or R404A';
  String get fieldLensMount => isSwahili ? 'Aina ya Mount ya Lenzi' : 'Lens Mount Standard';
  String get hintLensMount => isSwahili ? 'mfano: Sony E-Mount au PL Mount' : 'e.g. Sony E-Mount or PL Mount';
  String get fieldDepreciationYears => isSwahili ? 'Muda wa Kifaa Kuchakaa (Miaka)' : 'Useful Lifespan (Years)';
  String get fieldSalvageValue => isSwahili ? 'Thamani ya Mabaki Mwisho (TZS)' : 'Salvage Value (TZS)';
  String get bookValueLabel => isSwahili ? 'Thamani Vitabuni' : 'Book Value';
}
