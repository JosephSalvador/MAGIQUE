import 'package:flutter/material.dart';
import 'package:magique_bar_ui/bar_ui_kit.dart';

class _MockStockItem {
  final int id;
  final String name;
  final String category;
  final String unit;
  double mainStock;
  double activeStock;
  String location;
  double cost;
  int minAlert;
  final bool isToggle;
  bool available;

  _MockStockItem({
    required this.id,
    required this.name,
    required this.category,
    required this.unit,
    required this.mainStock,
    required this.activeStock,
    required this.location,
    required this.cost,
    required this.minAlert,
    this.isToggle = false,
    this.available = true,
  });
}

class _MockReceiveLog {
  final String time;
  final String item;
  final String qtyText;
  final String supplier;
  final double total;

  _MockReceiveLog({
    required this.time,
    required this.item,
    required this.qtyText,
    required this.supplier,
    required this.total,
  });
}

class _MockTransferLog {
  final String voucher;
  final String time;
  final String item;
  final double qty;
  final String unit;
  final String dest;
  final String staff;

  _MockTransferLog({
    required this.voucher,
    required this.time,
    required this.item,
    required this.qty,
    required this.unit,
    required this.dest,
    required this.staff,
  });
}

class PosStockManagerTab extends StatefulWidget {
  const PosStockManagerTab({Key? key}) : super(key: key);

  @override
  State<PosStockManagerTab> createState() => _PosStockManagerTabState();
}

class _PosStockManagerTabState extends State<PosStockManagerTab> {
  bool _allowSellWithoutStock = false;
  int _currentTabIndex = 0;
  String _selectedCategory = 'Zote';
  String _searchQuery = '';
  String _stockTakeLocation = 'Kaunta';

  final List<String> _categories = [
    'Zote',
    'Vinywaji',
    'Samaki',
    'Kuku',
    'Nyama',
    'Malighafi',
    'Supu'
  ];

  late List<_MockStockItem> _inventory;
  List<_MockReceiveLog> _receiveHistory = [];
  List<_MockTransferLog> _transferHistory = [];
  Map<int, double> _physicalCounts = {};

  // Receive Form State
  _MockStockItem? _recSelectedProduct;
  double _recQty = 1;
  double _recCost = 0;
  double _recUnitMult = 1;
  final TextEditingController _recQtyCtrl = TextEditingController(text: '1');
  final TextEditingController _recCostCtrl = TextEditingController();
  final TextEditingController _recSupplierCtrl = TextEditingController();

  // Transfer Form State
  _MockStockItem? _trSelectedProduct;
  String _trDest = 'Kaunta';
  String _trStaff = 'Barman — Musa';
  final TextEditingController _trQtyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initMockData();
    if (_inventory.isNotEmpty) {
      _recSelectedProduct = _inventory.firstWhere((i) => !i.isToggle, orElse: () => _inventory.first);
      if (_recSelectedProduct != null) {
        _recCostCtrl.text = _recSelectedProduct!.cost.toString();
        _recCost = _recSelectedProduct!.cost;
      }
      _trSelectedProduct = _inventory.firstWhere((i) => !i.isToggle, orElse: () => _inventory.first);
    }
  }

  void _initMockData() {
    _inventory = [
      _MockStockItem(id: 1, name: "Safari Lager", category: "Vinywaji", unit: "Chupa", mainStock: 120, activeStock: 24, location: "Kaunta", cost: 2200, minAlert: 12),
      _MockStockItem(id: 2, name: "Kilimanjaro Lager", category: "Vinywaji", unit: "Chupa", mainStock: 96, activeStock: 18, location: "Kaunta", cost: 2200, minAlert: 12),
      _MockStockItem(id: 3, name: "Serengeti Lite", category: "Vinywaji", unit: "Chupa", mainStock: 72, activeStock: 0, location: "Kaunta", cost: 2200, minAlert: 12),
      _MockStockItem(id: 4, name: "Soda Mchanganyiko", category: "Vinywaji", unit: "Chupa", mainStock: 144, activeStock: 36, location: "Kaunta", cost: 800, minAlert: 24),
      _MockStockItem(id: 5, name: "Maji 500ml", category: "Vinywaji", unit: "Chupa", mainStock: 120, activeStock: 24, location: "Kaunta", cost: 400, minAlert: 24),
      _MockStockItem(id: 6, name: "K-Vant 750ml", category: "Vinywaji", unit: "Chupa", mainStock: 12, activeStock: 3, location: "Kaunta", cost: 14000, minAlert: 4),
      _MockStockItem(id: 7, name: "Samaki Sato", category: "Samaki", unit: "Kipande", mainStock: 25, activeStock: 10, location: "Jikoni", cost: 11000, minAlert: 6),
      _MockStockItem(id: 8, name: "Samaki Changu", category: "Samaki", unit: "Kipande", mainStock: 15, activeStock: 5, location: "Jikoni", cost: 12000, minAlert: 5),
      _MockStockItem(id: 9, name: "Kuku Kienyeji", category: "Kuku", unit: "Kipande", mainStock: 18, activeStock: 6, location: "Jikoni", cost: 14000, minAlert: 5),
      _MockStockItem(id: 11, name: "Nyama ya Mbuzi", category: "Nyama", unit: "Kg", mainStock: 25, activeStock: 8, location: "Jikoni", cost: 13000, minAlert: 5),
      _MockStockItem(id: 14, name: "Mchele", category: "Malighafi", unit: "Kg", mainStock: 50, activeStock: 12, location: "Jikoni", cost: 2800, minAlert: 10),
      _MockStockItem(id: 17, name: "Supu ya Kongoro", category: "Supu", unit: "Sufuria", mainStock: 0, activeStock: 0, location: "Jikoni", cost: 0, minAlert: 0, isToggle: true, available: true),
    ];

    _receiveHistory = [
      _MockReceiveLog(time: "08:30", item: "Safari Lager", qtyText: "5 Kreti (Chupa 120)", supplier: "TBL Distributor", total: 264000),
      _MockReceiveLog(time: "09:15", item: "Nyama ya Mbuzi", qtyText: "25 Kg", supplier: "Soko la Kariakoo", total: 325000),
    ];

    _transferHistory = [
      _MockTransferLog(voucher: "VC-101", time: "10:00", item: "Safari Lager", qty: 24, unit: "Chupa", dest: "Kaunta", staff: "Barman — Musa"),
      _MockTransferLog(voucher: "VC-102", time: "10:15", item: "Samaki Sato", qty: 10, unit: "Kipande", dest: "Jikoni", staff: "Grill — Juma"),
    ];
  }

  void _toggleOverride() async {
    final pin = await BarClassic.promptPin(context, title: _allowSellWithoutStock ? 'ZIMA Ruhusu Kuuza Bila Stoo' : 'WASHA Ruhusu Kuuza Bila Stoo');
    if (pin == '1234') {
      setState(() {
        _allowSellWithoutStock = !_allowSellWithoutStock;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_allowSellWithoutStock ? '⚠️ Hali ya kuuza bila stoo IMEWASHWA!' : '🔒 Udhibiti wa stoo umerudishwa.'),
        backgroundColor: _allowSellWithoutStock ? Colors.orange.shade800 : Colors.green.shade800,
      ));
    } else if (pin != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN si sahihi!'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BarClassic.subtleSurface,
      body: Column(
        children: [
          if (_allowSellWithoutStock)
            Container(
              width: double.infinity,
              color: Colors.red.shade700,
              padding: const EdgeInsets.symmetric(vertical: 8),
              alignment: Alignment.center,
              child: const Text(
                '⚠️ TAHADHARI: Hali ya kuuza bila stoo imewashwa',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          _buildHeader(),
          _buildNavBar(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _buildCurrentTab(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      color: BarClassic.ink,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.green.shade600,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const Text('📦', style: TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('STOCK MANAGER POS', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  Text('Stoo Kuu • Kaunta (Bar) • Jikoni', style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
                ],
              ),
            ],
          ),
          ElevatedButton.icon(
            onPressed: _toggleOverride,
            icon: Icon(_allowSellWithoutStock ? Icons.lock_open : Icons.lock, size: 16),
            label: Text('RUHUSU KUUZA BILA STOO (${_allowSellWithoutStock ? 'ON' : 'OFF'})'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _allowSellWithoutStock ? Colors.red : Colors.grey.shade800,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavBar() {
    final tabs = [
      '📊 Stoo Yote',
      '📥 Ingiza Mzigo',
      '🔄 Toa Mzigo',
      '📝 Hesabu ya Jioni',
    ];

    return Container(
      color: BarClassic.surface,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: List.generate(tabs.length, (index) {
          final isActive = _currentTabIndex == index;
          return InkWell(
            onTap: () => setState(() => _currentTabIndex = index),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isActive ? BarClassic.ink : BarClassic.subtleSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                tabs[index],
                style: TextStyle(
                  color: isActive ? Colors.white : BarClassic.muted,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildCurrentTab() {
    switch (_currentTabIndex) {
      case 0:
        return _buildOverviewTab();
      case 1:
        return _buildReceiveTab();
      case 2:
        return _buildTransferTab();
      case 3:
        return _buildStockTakeTab();
      default:
        return const SizedBox();
    }
  }

  // ==================== TAB 1: OVERVIEW ====================

  Widget _buildOverviewTab() {
    final tracked = _inventory.where((i) => !i.isToggle).toList();
    final lowCount = tracked.where((i) => i.activeStock > 0 && i.activeStock <= i.minAlert).length;
    final outCount = tracked.where((i) => i.activeStock <= 0).length + _inventory.where((i) => i.isToggle && !i.available).length;
    final totalValue = tracked.fold(0.0, (sum, i) => sum + ((i.mainStock + i.activeStock) * i.cost));

    final filtered = _inventory.where((i) {
      final matchCat = _selectedCategory == 'Zote' || i.category == _selectedCategory;
      final matchSearch = i.name.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchCat && matchSearch;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final double width = (constraints.maxWidth - 36) / 4;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _buildKpiCard('Jumla ya Bidhaa', _inventory.length.toString(), '📦', Colors.blue),
                _buildKpiCard('Zinazokaribia Kuisha', lowCount.toString(), '⚠️', Colors.orange),
                _buildKpiCard('Zilizoisha (0)', outCount.toString(), '🚫', Colors.red),
                _buildKpiCard('Thamani ya Stoo', BarClassic.tzs(totalValue), '💰', Colors.green),
              ],
            );
          }
        ),
        const SizedBox(height: 16),
        BarClassic.card(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: TextField(
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search, size: 20),
                        hintText: 'Tafuta bidhaa...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _categories.map((c) {
                          final isActive = c == _selectedCategory;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              onTap: () => setState(() => _selectedCategory = c),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isActive ? BarClassic.ink : BarClassic.surface,
                                  border: Border.all(color: isActive ? BarClassic.ink : BarClassic.border),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  c,
                                  style: TextStyle(
                                    color: isActive ? Colors.white : BarClassic.muted,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: DataTable(
                  headingRowColor: MaterialStateProperty.all(BarClassic.subtleSurface),
                  columns: const [
                    DataColumn(label: Text('BIDHAA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    DataColumn(label: Text('KATEGORIA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    DataColumn(label: Text('KIPIMO', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    DataColumn(label: Text('STOO KUU', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    DataColumn(label: Text('KAUNTA/JIKONI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                    DataColumn(label: Text('HALI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11))),
                  ],
                  rows: filtered.map((item) {
                    if (item.isToggle) {
                      return DataRow(cells: [
                        DataCell(Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(BarClassic.tag(item.category)),
                        DataCell(Text(item.unit)),
                        const DataCell(Text('—')),
                        DataCell(Text(item.location, style: const TextStyle(color: BarClassic.muted))),
                        DataCell(
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: item.available ? Colors.green : Colors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            onPressed: () {
                              setState(() => item.available = !item.available);
                            },
                            child: Text(item.available ? '✅ IPO' : '🚫 IMEISHA', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          )
                        ),
                      ]);
                    }

                    Widget status;
                    if (item.activeStock <= 0) {
                      status = BarClassic.tag('Imeisha (${item.location})', bg: Colors.red.shade100, fg: Colors.red.shade900);
                    } else if (item.activeStock <= item.minAlert) {
                      status = BarClassic.tag('Chini (${item.location})', bg: Colors.orange.shade100, fg: Colors.orange.shade900);
                    } else {
                      status = BarClassic.tag('Sawa', bg: Colors.green.shade100, fg: Colors.green.shade900);
                    }

                    return DataRow(cells: [
                      DataCell(Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(BarClassic.tag(item.category)),
                      DataCell(Text(item.unit)),
                      DataCell(Text('${item.mainStock} ${item.unit}', style: const TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(Text('${item.activeStock} ${item.unit}', style: const TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(status),
                    ]);
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKpiCard(String label, String value, String icon, MaterialColor color) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BarClassic.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BarClassic.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: BarClassic.muted)),
              const SizedBox(height: 4),
              Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color.shade700)),
            ],
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: color.shade50, borderRadius: BorderRadius.circular(12)),
            alignment: Alignment.center,
            child: Text(icon, style: const TextStyle(fontSize: 20)),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 2: RECEIVE ====================

  Widget _buildReceiveTab() {
    final tracked = _inventory.where((i) => !i.isToggle).toList();
    final totalUnits = _recQty * _recUnitMult;
    final totalCost = totalUnits * _recCost;

    return Column(
      children: [
        BarClassic.card(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                color: BarClassic.subtleSurface,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('📥 Ingiza Mzigo Mpya (Stoo Kuu)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    BarClassic.tag('Manunuzi / Receiving', bg: Colors.blue.shade100, fg: Colors.blue.shade900),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        SizedBox(
                          width: 200,
                          child: DropdownButtonFormField<_MockStockItem>(
                            decoration: const InputDecoration(labelText: 'Chagua Bidhaa', border: OutlineInputBorder()),
                            value: _recSelectedProduct,
                            items: tracked.map((i) => DropdownMenuItem(value: i, child: Text(i.name))).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _recSelectedProduct = val;
                                  _recCost = val.cost;
                                  _recCostCtrl.text = val.cost.toString();
                                  _recUnitMult = 1; // Reset unit mult
                                });
                              }
                            },
                          ),
                        ),
                        SizedBox(
                          width: 200,
                          child: DropdownButtonFormField<double>(
                            decoration: const InputDecoration(labelText: 'Kipimo cha Manunuzi', border: OutlineInputBorder()),
                            value: _recUnitMult,
                            items: _recSelectedProduct?.category == 'Vinywaji'
                              ? const [
                                  DropdownMenuItem(value: 24, child: Text('Kreti (x24)')),
                                  DropdownMenuItem(value: 12, child: Text('Katoni (x12)')),
                                  DropdownMenuItem(value: 1, child: Text('Chupa (x1)')),
                                ]
                              : const [DropdownMenuItem(value: 1, child: Text('Kipimo (x1)'))],
                            onChanged: (val) {
                              if (val != null) setState(() => _recUnitMult = val);
                            },
                          ),
                        ),
                        SizedBox(
                          width: 120,
                          child: TextField(
                            controller: _recQtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Idadi', border: OutlineInputBorder()),
                            onChanged: (v) => setState(() => _recQty = double.tryParse(v) ?? 0),
                          ),
                        ),
                        SizedBox(
                          width: 200,
                          child: TextField(
                            controller: _recCostCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Bei ya Kipimo Kidogo (TZS)', border: OutlineInputBorder()),
                            onChanged: (v) => setState(() => _recCost = double.tryParse(v) ?? 0),
                          ),
                        ),
                        SizedBox(
                          width: 250,
                          child: TextField(
                            controller: _recSupplierCtrl,
                            decoration: const InputDecoration(labelText: 'Msambazaji / Soko', border: OutlineInputBorder()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: BarClassic.subtleSurface,
                        border: Border.all(color: BarClassic.border, style: BorderStyle.solid),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Jumla Inayoingia: $totalUnits ${_recSelectedProduct?.unit ?? ""}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 15)),
                              Text('Jumla ya Gharama: ${BarClassic.tzs(totalCost)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            ],
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            ),
                            onPressed: _submitReceive,
                            child: const Text('✅ INGIZA STOO KUU', style: TextStyle(fontWeight: FontWeight.bold)),
                          )
                        ],
                      ),
                    )
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        BarClassic.card(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('📜 Historia ya Manunuzi (Leo)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              SizedBox(
                width: double.infinity,
                child: DataTable(
                  headingRowColor: MaterialStateProperty.all(BarClassic.subtleSurface),
                  columns: const [
                    DataColumn(label: Text('MUDA')),
                    DataColumn(label: Text('BIDHAA')),
                    DataColumn(label: Text('KIASI KILICHOINGIA')),
                    DataColumn(label: Text('MSAMBAZAJI')),
                    DataColumn(label: Text('JUMLA (TZS)')),
                  ],
                  rows: _receiveHistory.map((r) => DataRow(cells: [
                    DataCell(Text(r.time)),
                    DataCell(Text(r.item, style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(BarClassic.tag(r.qtyText, bg: Colors.green.shade50, fg: Colors.green.shade800)),
                    DataCell(Text(r.supplier)),
                    DataCell(Text(BarClassic.tzs(r.total), style: const TextStyle(fontWeight: FontWeight.bold))),
                  ])).toList(),
                ),
              )
            ],
          ),
        )
      ],
    );
  }

  void _submitReceive() {
    if (_recSelectedProduct == null || _recQty <= 0) return;

    final totalUnits = _recQty * _recUnitMult;

    setState(() {
      _recSelectedProduct!.mainStock += totalUnits;
      if (_recCost > 0) {
        _recSelectedProduct!.cost = _recCost;
      }

      final qtyText = _recUnitMult > 1
          ? '$_recQty Box ($totalUnits ${_recSelectedProduct!.unit})'
          : '$totalUnits ${_recSelectedProduct!.unit}';

      _receiveHistory.insert(0, _MockReceiveLog(
        time: TimeOfDay.now().format(context),
        item: _recSelectedProduct!.name,
        qtyText: qtyText,
        supplier: _recSupplierCtrl.text.isEmpty ? 'Manunuzi ya Kawaida' : _recSupplierCtrl.text,
        total: totalUnits * _recCost,
      ));

      _recQty = 1;
      _recQtyCtrl.text = '1';
      _recSupplierCtrl.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('✅ ${_recSelectedProduct!.name} (+$totalUnits) imeingizwa Stoo Kuu!'),
      backgroundColor: Colors.green,
    ));
  }

  // ==================== TAB 3: TRANSFER ====================

  Widget _buildTransferTab() {
    final tracked = _inventory.where((i) => !i.isToggle).toList();

    return Column(
      children: [
        BarClassic.card(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                color: BarClassic.subtleSurface,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('🔄 Toa Mzigo Kutoka Stoo Kuu', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    BarClassic.tag('Daily Stock Issue', bg: Colors.orange.shade100, fg: Colors.orange.shade900),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        SizedBox(
                          width: 250,
                          child: DropdownButtonFormField<_MockStockItem>(
                            decoration: const InputDecoration(labelText: 'Chagua Bidhaa (Salio Stoo Kuu)', border: OutlineInputBorder()),
                            value: _trSelectedProduct,
                            items: tracked.map((i) => DropdownMenuItem(value: i, child: Text('${i.name} (${i.mainStock} ${i.unit})'))).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _trSelectedProduct = val);
                            },
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: DropdownButtonFormField<String>(
                            decoration: const InputDecoration(labelText: 'Eneo Linapokwenda', border: OutlineInputBorder()),
                            value: _trDest,
                            items: const [
                              DropdownMenuItem(value: 'Kaunta', child: Text('Kaunta (Bar)')),
                              DropdownMenuItem(value: 'Jikoni', child: Text('Jikoni (Kitchen)')),
                            ],
                            onChanged: (val) {
                              if (val != null) setState(() => _trDest = val);
                            },
                          ),
                        ),
                        SizedBox(
                          width: 120,
                          child: TextField(
                            controller: _trQtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(labelText: 'Idadi (${_trSelectedProduct?.unit ?? ""})', border: const OutlineInputBorder()),
                          ),
                        ),
                        SizedBox(
                          width: 200,
                          child: DropdownButtonFormField<String>(
                            decoration: const InputDecoration(labelText: 'Mpokeaji', border: OutlineInputBorder()),
                            value: _trStaff,
                            items: const [
                              DropdownMenuItem(value: 'Barman — Musa', child: Text('Barman — Musa')),
                              DropdownMenuItem(value: 'Barman — Kelvin', child: Text('Barman — Kelvin')),
                              DropdownMenuItem(value: 'Mpishi Mkuu — Mama Asha', child: Text('Mpishi Mkuu — Mama Asha')),
                              DropdownMenuItem(value: 'Grill — Juma', child: Text('Grill — Juma')),
                            ],
                            onChanged: (val) {
                              if (val != null) setState(() => _trStaff = val);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: BarClassic.subtleSurface,
                        border: Border.all(color: BarClassic.border, style: BorderStyle.solid),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Salio la Stoo Kuu Sasa: ${_trSelectedProduct?.mainStock ?? 0} ${_trSelectedProduct?.unit ?? ""}',
                            style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 15)),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange.shade700,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            ),
                            onPressed: _submitTransfer,
                            icon: const Icon(Icons.print),
                            label: const Text('TOA MZIGO & CHAPA VOCHA', style: TextStyle(fontWeight: FontWeight.bold)),
                          )
                        ],
                      ),
                    )
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        BarClassic.card(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('📋 Historia ya Mzigo Uliotolewa (Leo)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              SizedBox(
                width: double.infinity,
                child: DataTable(
                  headingRowColor: MaterialStateProperty.all(BarClassic.subtleSurface),
                  columns: const [
                    DataColumn(label: Text('VOCHA #')),
                    DataColumn(label: Text('MUDA')),
                    DataColumn(label: Text('BIDHAA')),
                    DataColumn(label: Text('KIASI')),
                    DataColumn(label: Text('ENEO')),
                    DataColumn(label: Text('MPOKEAJI')),
                  ],
                  rows: _transferHistory.map((t) => DataRow(cells: [
                    DataCell(Text(t.voucher, style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(Text(t.time)),
                    DataCell(Text(t.item, style: const TextStyle(fontWeight: FontWeight.bold))),
                    DataCell(BarClassic.tag('${t.qty} ${t.unit}', bg: Colors.blue.shade50, fg: Colors.blue.shade900)),
                    DataCell(Text(t.dest)),
                    DataCell(Text(t.staff)),
                  ])).toList(),
                ),
              )
            ],
          ),
        )
      ],
    );
  }

  void _submitTransfer() {
    final qty = double.tryParse(_trQtyCtrl.text) ?? 0;
    if (_trSelectedProduct == null || qty <= 0) return;

    if (qty > _trSelectedProduct!.mainStock) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Imeshindikana! Stoo Kuu ina ${_trSelectedProduct!.mainStock} pekee.'),
        backgroundColor: Colors.red,
      ));
      return;
    }

    setState(() {
      _trSelectedProduct!.mainStock -= qty;
      _trSelectedProduct!.activeStock += qty;
      _trSelectedProduct!.location = _trDest;

      _transferHistory.insert(0, _MockTransferLog(
        voucher: 'VC-${103 + _transferHistory.length}',
        time: TimeOfDay.now().format(context),
        item: _trSelectedProduct!.name,
        qty: qty,
        unit: _trSelectedProduct!.unit,
        dest: _trDest,
        staff: _trStaff,
      ));

      _trQtyCtrl.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('🔄 Mzigo umetolewa kwenda $_trDest!'),
      backgroundColor: Colors.green,
    ));
  }

  // ==================== TAB 4: STOCK-TAKE ====================

  Widget _buildStockTakeTab() {
    final items = _inventory.where((i) => !i.isToggle && i.location == _stockTakeLocation).toList();

    double totalLoss = 0;

    return BarClassic.card(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: BarClassic.subtleSurface,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('📝 Hesabu ya Jioni — Uhakiki & Upotevu', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    Text('Ingiza idadi halisi uliyohesabu mkononi', style: TextStyle(fontSize: 12, color: BarClassic.muted)),
                  ],
                ),
                Row(
                  children: [
                    _buildLocationPill('Kaunta'),
                    const SizedBox(width: 8),
                    _buildLocationPill('Jikoni'),
                  ],
                )
              ],
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: DataTable(
              headingRowColor: MaterialStateProperty.all(BarClassic.subtleSurface),
              columns: const [
                DataColumn(label: Text('BIDHAA')),
                DataColumn(label: Text('KIPIMO')),
                DataColumn(label: Text('SALIO (MFUMO)')),
                DataColumn(label: Text('HALISI (COUNT)')),
                DataColumn(label: Text('TOFAUTI (VARIANCE)')),
                DataColumn(label: Text('HASARA (TZS)')),
              ],
              rows: items.map((item) {
                final physical = _physicalCounts.containsKey(item.id) ? _physicalCounts[item.id]! : item.activeStock;
                final variance = physical - item.activeStock;
                final loss = variance < 0 ? variance.abs() * item.cost : 0.0;
                totalLoss += loss;

                Widget varBadge;
                if (variance < 0) {
                  varBadge = BarClassic.tag('$variance (Upungufu)', bg: Colors.red.shade100, fg: Colors.red.shade900);
                } else if (variance > 0) {
                  varBadge = BarClassic.tag('+$variance (Ziada)', bg: Colors.blue.shade100, fg: Colors.blue.shade900);
                } else {
                  varBadge = BarClassic.tag('0 (Sawa)', bg: Colors.green.shade100, fg: Colors.green.shade900);
                }

                return DataRow(cells: [
                  DataCell(Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text(item.unit)),
                  DataCell(Text('${item.activeStock}', style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(
                    SizedBox(
                      width: 80,
                      height: 36,
                      child: TextField(
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        controller: TextEditingController(text: physical == item.activeStock ? '' : physical.toString()),
                        onChanged: (val) {
                          setState(() {
                            final parsed = double.tryParse(val);
                            if (parsed != null) {
                              _physicalCounts[item.id] = parsed;
                            } else if (val.isEmpty) {
                              _physicalCounts.remove(item.id);
                            }
                          });
                        },
                      ),
                    ),
                  ),
                  DataCell(varBadge),
                  DataCell(Text(
                    loss > 0 ? BarClassic.tzs(loss) : 'TZS 0',
                    style: TextStyle(fontWeight: FontWeight.bold, color: loss > 0 ? Colors.red : BarClassic.muted)
                  )),
                ]);
              }).toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: BarClassic.subtleSurface,
                border: Border.all(color: BarClassic.border, style: BorderStyle.solid),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text('Jumla ya Hasara ($_stockTakeLocation):', style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(width: 8),
                      Text(BarClassic.tzs(totalLoss), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 17)),
                    ],
                  ),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                        onPressed: () {
                          setState(() {
                            for (var item in items) {
                              if (_physicalCounts.containsKey(item.id)) {
                                item.activeStock = _physicalCounts[item.id]!;
                              }
                            }
                            _physicalCounts.clear();
                          });
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('💾 Hesabu ya $_stockTakeLocation imehifadhiwa kikamilifu!'),
                            backgroundColor: Colors.green,
                          ));
                        },
                        icon: const Icon(Icons.save),
                        label: const Text('Hifadhi Hesabu'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: BarClassic.ink, foregroundColor: Colors.white),
                        onPressed: () {},
                        icon: const Icon(Icons.print),
                        label: const Text('Print 80mm'),
                      ),
                    ],
                  )
                ],
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildLocationPill(String name) {
    final isActive = _stockTakeLocation == name;
    return InkWell(
      onTap: () => setState(() {
        _stockTakeLocation = name;
        _physicalCounts.clear();
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? BarClassic.ink : Colors.white,
          border: Border.all(color: isActive ? BarClassic.ink : BarClassic.border),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          name == 'Kaunta' ? '🍺 Kaunta (Bar)' : '🍳 Jikoni (Kitchen)',
          style: TextStyle(
            color: isActive ? Colors.white : BarClassic.muted,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
