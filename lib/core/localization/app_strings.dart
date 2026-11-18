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
      : 'Quickly register new equipment, dispatch gear to jobs, receive returned items, and send broken items to fundi.';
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
      ? 'Ingiza kifaa kipya stoo kwa haraka, mfano kamera, spika, nyaya, stendi au taa.'
      : 'Quickly add new equipment to store: cameras, speakers, cables, lights, or staging gear.';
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
  String btnRegisterGear(String tag) => isSwahili
      ? 'Hifadhi Kifaa (Stika: $tag)'
      : 'Save Equipment (Tag: $tag)';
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

  // Holding Portfolio Tab
  String get kpiTotalValue => isSwahili ? 'Thamani ya Vifaa Vyote' : 'Total Equipment Value';
  String get kpiTotalValueSub => isSwahili ? 'Jumla ya makampuni yote' : 'Across all company units';
  String get kpiTotalCount => isSwahili ? 'Jumla ya Vifaa Stoo' : 'Total Equipment Count';
  String get kpiTotalCountSub => isSwahili ? 'Vifaa vyote vinavyofuatiliwa' : 'All tracked equipment';
  String get kpiInField => isSwahili ? 'Vifaa Vilivyopo Kazini' : 'Equipment Out on Jobs';
  String get kpiInFieldSub => isSwahili ? 'Kwenye shoo, matukio & wafanyakazi' : 'Concerts, shoots & staff custody';
  String get kpiInRepair => isSwahili ? 'Vifaa Vilivyopo kwa Fundi' : 'Equipment in Repair';
  String get kpiInRepairSubAlert => isSwahili ? 'Vibovu vinavyotengenezwa' : 'Broken items in repair';
  String get kpiInRepairSubOk => isSwahili ? 'Vifaa vyote ni vizima' : 'All gear operational';
  String get subsidiariesTitle => isSwahili ? 'Mgawanyo wa Vifaa Kwenye Kampuni Zetu' : 'Equipment by Company Unit';

  // My In-Hand Gear Tab
  String myGearTitle(String name) => isSwahili ? 'Vifaa Nilivyonavyo Mimi Mkononi ($name)' : 'Equipment Currently With Me ($name)';
  String get myGearSubtitle => isSwahili
      ? 'Vifaa hivi ulikabidhiwa na stoo kwa ajili ya kazi yako. Unawajibika kuvitunza hadi utakapovirudisha stoo.'
      : 'Equipment issued to you by the store. You are responsible for proper care until returned to store.';
  String get myGearEmpty => isSwahili ? 'Huna kifaa chochote ulichokabidhiwa kwa sasa.' : 'You have no equipment checked out right now.';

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
}
