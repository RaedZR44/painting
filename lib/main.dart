import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyApp());
}

const _green = Color(0xFF376B4A);
const _greenDark = Color(0xFF28523A);
const _greenSoft = Color(0xFFE8F0E9);
const _ink = Color(0xFF252B25);
const _muted = Color(0xFF858B82);
const _line = Color(0xFFE9EBE3);
const _paper = Color(0xFFFFFFFF);
const _storageKey = 'paint-estimator-history';

enum _Page { calculator, history }

class PaintCalculation {
  const PaintCalculation({
    required this.id,
    required this.room,
    required this.width,
    required this.height,
    required this.coats,
    required this.area,
    required this.liters,
    this.date,
  });

  final String id;
  final String room;
  final double width;
  final double height;
  final int coats;
  final double area;
  final double liters;
  final DateTime? date;

  PaintCalculation withDate(DateTime value) => PaintCalculation(
    id: id,
    room: room,
    width: width,
    height: height,
    coats: coats,
    area: area,
    liters: liters,
    date: value,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'room': room,
    'width': width,
    'height': height,
    'coats': coats,
    'area': area,
    'liters': liters,
    'date': date!.toIso8601String(),
  };

  factory PaintCalculation.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final room = json['room'];
    final width = json['width'];
    final height = json['height'];
    final coats = json['coats'];
    final area = json['area'];
    final liters = json['liters'];
    final date = DateTime.tryParse(json['date'] as String? ?? '');
    if (id is! String ||
        room is! String ||
        width is! num ||
        height is! num ||
        coats is! int ||
        area is! num ||
        liters is! num ||
        date == null ||
        !width.isFinite ||
        !height.isFinite ||
        !area.isFinite ||
        !liters.isFinite) {
      throw const FormatException(
        'Saved history contains invalid calculations.',
      );
    }
    return PaintCalculation(
      id: id,
      room: room,
      width: width.toDouble(),
      height: height.toDouble(),
      coats: coats,
      area: area.toDouble(),
      liters: liters.toDouble(),
      date: date,
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Paint Quantity Estimator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: _green),
        scaffoldBackgroundColor: const Color(0xFFF7F7F2),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7F7F2),
          foregroundColor: _ink,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFBFCF9),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _green),
          ),
        ),
      ),
      home: const PaintEstimatorPage(),
    );
  }
}

class PaintEstimatorPage extends StatefulWidget {
  const PaintEstimatorPage({super.key});

  @override
  State<PaintEstimatorPage> createState() => _PaintEstimatorPageState();
}

class _PaintEstimatorPageState extends State<PaintEstimatorPage> {
  final _roomController = TextEditingController();
  final _widthController = TextEditingController();
  final _heightController = TextEditingController();
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  List<PaintCalculation> _records = [];
  PaintCalculation? _result;
  _Page _page = _Page.calculator;
  int _coats = 2;
  String _roomFilter = 'all';
  String _formError = '';
  String _notice = '';
  String _storageError = '';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _roomController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString(_storageKey);
      if (saved == null) return;
      final decoded = jsonDecode(saved);
      if (decoded is! List) {
        throw const FormatException(
          'Saved history contains invalid calculations.',
        );
      }
      final records = decoded.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException(
            'Saved history contains invalid calculations.',
          );
        }
        return PaintCalculation.fromJson(item);
      }).toList();
      if (!mounted) return;
      setState(() {
        _records = records;
      });
    } catch (error) {
      debugPrint('Unable to read saved paint history: $error');
      if (!mounted) return;
      setState(() {
        _storageError = 'Saved history could not be read. New calculations can still be made.';
      });
    }
  }

  Future<bool> _persistRecords(List<PaintCalculation> records) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(
        _storageKey,
        jsonEncode(records.map((record) => record.toJson()).toList()),
      );
      if (!saved) throw StateError('The device declined the storage update.');
      if (!mounted) return false;
      setState(() {
        _records = records;
        _storageError = '';
      });
      return true;
    } catch (error) {
      debugPrint('Unable to save paint history: $error');
      if (mounted) {
        setState(() {
          _storageError = 'Your device could not save this change. Check available storage and try again.';
        });
      }
      return false;
    }
  }

  void _calculate() {
    final room = _roomController.text.trim();
    final width = double.tryParse(_widthController.text.trim());
    final height = double.tryParse(_heightController.text.trim());
    String? error;
    if (room.isEmpty) {
      error =
          'Add a room name so this wall can be included in the right totals.';
    } else if (width == null || !width.isFinite || width <= 0) {
      error = 'Enter a wall width greater than 0 meters.';
    } else if (height == null || !height.isFinite || height <= 0) {
      error = 'Enter a wall height greater than 0 meters.';
    } else if (_coats < 1 || _coats > 10) {
      error = 'Choose a number of coats from 1 to 10.';
    } else {
      final area = width * height;
      final liters = (area * _coats) / 10;
      if (!area.isFinite || !liters.isFinite) {
        error = 'Those measurements are too large to calculate. Please enter smaller values.';
      } else {
        setState(() {
          _result = PaintCalculation(
            id: '${DateTime.now().microsecondsSinceEpoch}',
            room: room,
            width: width,
            height: height,
            coats: _coats,
            area: area,
            liters: liters,
          );
          _formError = '';
          _notice = '';
        });
        return;
      }
    }
    setState(() {
      _formError = error!;
      _notice = '';
    });
  }

  Future<void> _saveCalculation() async {
    final result = _result;
    if (result == null || _records.any((record) => record.id == result.id)) {
      return;
    }
    final saved = await _persistRecords([
      result.withDate(DateTime.now()),
      ..._records,
    ]);
    if (saved && mounted) {
      setState(() {
        _notice = 'Calculation saved to your history.';
      });
    }
  }

  Future<bool> _confirm(String title, String message, String action) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(action, style: const TextStyle(color: _greenDark)),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _removeRecord(PaintCalculation record) async {
    if (!await _confirm(
      'Remove calculation?',
      'Remove this calculation from your history?',
      'Remove',
    )) {
      return;
    }
    await _persistRecords(
      _records.where((saved) => saved.id != record.id).toList(),
    );
  }

  Future<void> _clearHistory() async {
    if (_records.isEmpty ||
        !await _confirm(
          'Clear history?',
          'Delete all saved calculations? This cannot be undone.',
          'Delete all',
        )) {
      return;
    }
    if (await _persistRecords([]) && mounted) {
      setState(() {
        _searchController.clear();
        _roomFilter = 'all';
      });
    }
  }

  void _navigate(_Page page) {
    setState(() {
      _page = page;
      _notice = '';
    });
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    }
  }

  double _roomTotal(String room) {
    final normalized = room.trim().toLowerCase();
    if (normalized.isEmpty) return 0;
    return _records
        .where((record) => record.room.trim().toLowerCase() == normalized)
        .fold(0, (total, record) => total + record.liters);
  }

  double get _totalLiters =>
      _records.fold(0, (total, record) => total + record.liters);

  double get _totalArea =>
      _records.fold(0, (total, record) => total + record.area);

  int get _roomCount =>
      _records.map((record) => record.room.trim().toLowerCase()).toSet().length;

  List<String> get _savedRooms {
    final rooms = _records.map((record) => record.room).toSet().toList();
    rooms.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return rooms;
  }

  List<PaintCalculation> get _filteredRecords {
    final query = _searchController.text.trim().toLowerCase();
    final records = _records.where((record) {
      final matchesRoom = _roomFilter == 'all' || record.room == _roomFilter;
      final matchesQuery =
          query.isEmpty || record.room.toLowerCase().contains(query);
      return matchesRoom && matchesQuery;
    }).toList()..sort((a, b) => b.date!.compareTo(a.date!));
    return records;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: _page == _Page.calculator
                          ? _buildCalculatorPage()
                          : _buildHistoryPage(),
                    ),
                  ),
                ),
              ),
            ),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Column(
            children: [
              SizedBox(
                height: 74,
                child: Row(
                  children: [
                    InkWell(
                      key: const ValueKey('brand-home'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _navigate(_Page.calculator),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: _green,
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(12),
                                topRight: Radius.circular(12),
                                bottomRight: Radius.circular(12),
                                bottomLeft: Radius.circular(4),
                              ),
                            ),
                            child: const Icon(
                              Icons.format_paint,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Paint',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: _ink,
                                ),
                              ),
                              Text(
                                'QUANTITY ESTIMATOR',
                                style: TextStyle(
                                  color: _green,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    _navButton(
                      'Calculator',
                      Icons.calculate_outlined,
                      _Page.calculator,
                    ),
                    const SizedBox(width: 4),
                    _navButton(
                      'History',
                      Icons.history,
                      _Page.history,
                      count: _records.length,
                    ),
                    if (MediaQuery.sizeOf(context).width > 900) ...[
                      const SizedBox(width: 16),
                      const Icon(
                        Icons.circle,
                        size: 8,
                        color: Color(0xFF78AA7D),
                      ),
                      const SizedBox(width: 7),
                      const Text(
                        'Saved on this device',
                        style: TextStyle(color: _muted, fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1, color: _line),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navButton(String label, IconData icon, _Page page, {int count = 0}) {
    final selected = _page == page;
    return TextButton.icon(
      onPressed: () => _navigate(page),
      icon: Icon(icon, size: 17),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          if (count > 0) ...[
            const SizedBox(width: 6),
            CircleAvatar(
              radius: 9,
              backgroundColor: _green,
              child: Text(
                '$count',
                style: const TextStyle(color: Colors.white, fontSize: 9),
              ),
            ),
          ],
        ],
      ),
      style: TextButton.styleFrom(
        foregroundColor: selected ? _green : const Color(0xFF737B72),
        backgroundColor: selected ? _greenSoft : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    );
  }

  Widget _buildCalculatorPage() {
    final result = _result;
    final alreadySaved =
        result != null && _records.any((record) => record.id == result.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageIntro(
          eyebrow: 'YOUR PROJECT, IN FULL COLOR',
          title: 'Let’s get your\npaint plan right.',
          subtitle: 'Measure a wall, get a clear estimate, and keep every room’s paint plan in one place.',
          icon: Icons.format_paint,
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final stacked = constraints.maxWidth < 760;
            final form = _buildCalculatorForm();
            final resultColumn = _buildResultColumn(result, alreadySaved);
            if (stacked) {
              return Column(
                children: [form, const SizedBox(height: 16), resultColumn],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 11, child: form),
                const SizedBox(width: 20),
                Expanded(flex: 9, child: resultColumn),
              ],
            );
          },
        ),
        const SizedBox(height: 36),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Eyebrow('THE BIG PICTURE'),
                  SizedBox(height: 5),
                  Text(
                    'Your paint totals',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => _navigate(_Page.history),
              icon: const Text('View history'),
              label: const Icon(Icons.arrow_forward, size: 16),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 560;
            final cards = [
              _SummaryCard(
                icon: Icons.water_drop_outlined,
                label: 'This wall',
                value: result == null ? '—' : '${_format(result.liters)} L',
                highlighted: true,
              ),
              _SummaryCard(
                icon: Icons.meeting_room_outlined,
                label:
                    'Room total${_roomController.text.trim().isEmpty ? '' : ' · ${_roomController.text.trim()}'}',
                value: '${_format(_roomTotal(_roomController.text))} L',
              ),
              _SummaryCard(
                icon: Icons.home_outlined,
                label: 'House total',
                value: '${_format(_totalLiters)} L',
              ),
            ];
            return compact
                ? Column(
                    children: [
                      for (final card in cards) ...[
                        card,
                        const SizedBox(height: 10),
                      ],
                    ],
                  )
                : Row(
                    children: [
                      for (var index = 0; index < cards.length; index++) ...[
                        Expanded(child: cards[index]),
                        if (index != cards.length - 1)
                          const SizedBox(width: 12),
                      ],
                    ],
                  );
          },
        ),
        const Padding(
          padding: EdgeInsets.only(top: 12, bottom: 28),
          child: Text(
            '◷  Room and house totals include calculations you’ve saved to history.',
            style: TextStyle(fontSize: 11, color: _muted),
          ),
        ),
      ],
    );
  }

  Widget _pageIntro({
    required String eyebrow,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Eyebrow(eyebrow),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 40,
                    height: 1.12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.5,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Text(
                    subtitle,
                    style: const TextStyle(
                      color: _muted,
                      height: 1.7,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (MediaQuery.sizeOf(context).width > 560)
            Padding(
              padding: const EdgeInsets.only(left: 20, right: 28),
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  color: const Color(0xFFE9F0E5),
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: const Color(0xFFDCE6D8)),
                ),
                child: Icon(icon, color: _green, size: 52),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCalculatorForm() {
    return _Panel(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _PanelTitle(
            icon: Icons.straighten,
            title: 'Wall details',
            subtitle: 'One wall at a time. We’ll do the math.',
            trailing: 'STEP 01',
          ),
          const SizedBox(height: 20),
          const _FieldLabel('Room name'),
          TextField(
            key: const ValueKey('room-field'),
            controller: _roomController,
            maxLength: 50,
            buildCounter: (
              _, {
              required currentLength,
              required isFocused,
              maxLength,
            }) => null,
            decoration: const InputDecoration(
              hintText: 'e.g. Living room',
              prefixIcon: Icon(Icons.meeting_room_outlined, size: 19),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 6, bottom: 16),
            child: Text(
              'Walls with the same room name are grouped together.',
              style: TextStyle(color: _muted, fontSize: 10),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 430;
              final widthField = _measurementField(
                label: 'Wall width',
                hint: '4.0',
                controller: _widthController,
                key: const ValueKey('width-field'),
              );
              final heightField = _measurementField(
                label: 'Wall height',
                hint: '3.0',
                controller: _heightController,
                key: const ValueKey('height-field'),
              );
              if (narrow) {
                return Column(
                  children: [
                    widthField,
                    const SizedBox(height: 14),
                    heightField,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: widthField),
                  const SizedBox(width: 12),
                  Expanded(child: heightField),
                ],
              );
            },
          ),
          const SizedBox(height: 17),
          const _FieldLabel('Number of coats'),
          DropdownButtonFormField<int>(
            key: const ValueKey('coats-dropdown'),
            initialValue: _coats,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.layers_outlined, size: 19),
            ),
            items: [
              for (var count = 1; count <= 10; count++)
                DropdownMenuItem(
                  value: count,
                  child: Text('$count ${count == 1 ? 'coat' : 'coats'}'),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _coats = value);
            },
          ),
          if (_formError.isNotEmpty) _Message(_formError, error: true),
          if (_storageError.isNotEmpty) _Message(_storageError, error: true),
          if (_notice.isNotEmpty) _Message(_notice, error: false),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('calculate-button'),
              onPressed: _calculate,
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: const Text('Calculate paint'),
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(47),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Center(
              child: Text(
                '◌  Calculated at 10 m² of coverage per liter',
                style: TextStyle(color: _muted, fontSize: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _measurementField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required Key key,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label),
        TextField(
          key: key,
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: hint,
            suffixText: 'meters',
            suffixStyle: const TextStyle(color: _muted, fontSize: 11),
          ),
        ),
      ],
    );
  }

  Widget _buildResultColumn(PaintCalculation? result, bool alreadySaved) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          height: 395,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF38664A),
            borderRadius: BorderRadius.circular(13),
          ),
          child: result == null
              ? _emptyEstimate()
              : _populatedEstimate(result, alreadySaved),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F2EB),
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 17, color: _green),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Based on 10 m² per liter per coat. Actual paint coverage may vary depending on the paint product and surface.',
                  style: TextStyle(color: _muted, fontSize: 10, height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _emptyEstimate() {
    return Column(
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'YOUR ESTIMATE',
              style: TextStyle(
                color: Color(0xFFC4D2C4),
                fontSize: 10,
                letterSpacing: 1.5,
              ),
            ),
            _ResultBadge(),
          ],
        ),
        const Spacer(),
        const CircleAvatar(
          radius: 27,
          backgroundColor: Color(0x1AFFFFFF),
          child: Icon(
            Icons.water_drop_outlined,
            color: Color(0xFFDBB58C),
            size: 28,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Your estimate\nwill live here.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            height: 1.15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Add your wall measurements and hit calculate to see how much paint you’ll need.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFFD0DDCF), fontSize: 11, height: 1.6),
        ),
        const SizedBox(height: 20),
        const Text(
          '4 m     ───     3 m     →     2.4 L',
          style: TextStyle(color: Color(0xFFE9BB8F), fontSize: 12),
        ),
        const Spacer(),
      ],
    );
  }

  Widget _populatedEstimate(PaintCalculation result, bool alreadySaved) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'YOUR ESTIMATE',
              style: TextStyle(
                color: Color(0xFFC4D2C4),
                fontSize: 10,
                letterSpacing: 1.5,
              ),
            ),
            _ResultBadge(),
          ],
        ),
        const SizedBox(height: 24),
        Text.rich(
          TextSpan(
            text: _format(result.liters),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 57,
              fontWeight: FontWeight.w700,
              letterSpacing: -3,
            ),
            children: const [
              TextSpan(
                text: ' L',
                style: TextStyle(color: Color(0xFFDFB58C), fontSize: 28),
              ),
            ],
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'That’s your estimate for this wall.',
          style: TextStyle(color: Color(0xFFD0DDCF), fontSize: 11),
        ),
        const SizedBox(height: 16),
        const Divider(color: Color(0x40FFFFFF), height: 1),
        _breakdownRow('Wall area', '${_format(result.area)} m²'),
        _breakdownRow(
          'Number of coats',
          '${result.coats} ${result.coats == 1 ? 'coat' : 'coats'}',
        ),
        _breakdownRow('Room', result.room),
        const Divider(color: Color(0x40FFFFFF), height: 1),
        const SizedBox(height: 15),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const ValueKey('save-button'),
            onPressed: alreadySaved ? null : _saveCalculation,
            icon: Icon(alreadySaved ? Icons.check : Icons.add, size: 18),
            label: Text(alreadySaved ? 'Saved to history' : 'Save to history'),
            style: OutlinedButton.styleFrom(
              backgroundColor: alreadySaved
                  ? Colors.transparent
                  : const Color(0xFFF7F7EF),
              foregroundColor: alreadySaved ? Colors.white : _greenDark,
              disabledForegroundColor: Colors.white,
              side: BorderSide(
                color: alreadySaved ? Colors.white38 : const Color(0xFFF7F7EF),
              ),
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _breakdownRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFFD2DFD1), fontSize: 11),
            ),
          ),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryPage() {
    final filtered = _filteredRecords;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 30),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 560;
              final heading = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  _Eyebrow('YOUR PROJECT JOURNAL'),
                  SizedBox(height: 14),
                  Text(
                    'Every room,\nall in one place.',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 38,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.4,
                    ),
                  ),
                  SizedBox(height: 9),
                  Text(
                    'A running record of your walls, rooms, and paint plans.',
                    style: TextStyle(color: _muted, fontSize: 13),
                  ),
                ],
              );
              final addButton = FilledButton.icon(
                onPressed: () => _navigate(_Page.calculator),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add a calculation'),
                style: FilledButton.styleFrom(backgroundColor: _green),
              );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [heading, const SizedBox(height: 18), addButton],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: heading),
                  addButton,
                ],
              );
            },
          ),
        ),
        if (_storageError.isNotEmpty) _Message(_storageError, error: true),
        _buildHistoryStats(),
        const SizedBox(height: 22),
        _buildHistoryPanel(filtered),
        const SizedBox(height: 26),
      ],
    );
  }

  Widget _buildHistoryStats() {
    final cards = [
      _SummaryCard(
        icon: Icons.calculate_outlined,
        label: 'Calculations',
        value: '${_records.length}',
      ),
      _SummaryCard(
        icon: Icons.water_drop_outlined,
        label: 'Paint estimated',
        value: '${_format(_totalLiters)} L',
      ),
      _SummaryCard(
        icon: Icons.meeting_room_outlined,
        label: 'Rooms covered',
        value: '$_roomCount',
      ),
      _SummaryCard(
        icon: Icons.straighten,
        label: 'Wall area',
        value: '${_format(_totalArea)} m²',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 460
            ? 1
            : constraints.maxWidth < 760
            ? 2
            : 4;
        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: columns == 1 ? 4.2 : 2.25,
          children: cards,
        );
      },
    );
  }

  Widget _buildHistoryPanel(List<PaintCalculation> records) {
    return _Panel(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saved calculations',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Your locally saved paint estimates.',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (_records.isNotEmpty)
                TextButton.icon(
                  onPressed: _clearHistory,
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: const Text('Clear all'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF9A5D50),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 500;
              final search = TextField(
                key: const ValueKey('history-search'),
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search rooms...',
                  prefixIcon: const Icon(Icons.search, size: 19),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close, size: 17),
                        ),
                ),
                onChanged: (_) => setState(() {}),
              );
              final filter = DropdownButtonFormField<String>(
                key: const ValueKey('room-filter'),
                initialValue: _roomFilter,
                decoration: const InputDecoration(
                  labelText: 'Room',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                items: [
                  const DropdownMenuItem(
                    value: 'all',
                    child: Text('All rooms'),
                  ),
                  for (final room in _savedRooms)
                    DropdownMenuItem(value: room, child: Text(room)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _roomFilter = value);
                },
              );
              if (narrow) {
                return Column(
                  children: [search, const SizedBox(height: 10), filter],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 3, child: search),
                  const SizedBox(width: 10),
                  Expanded(flex: 2, child: filter),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          if (records.isEmpty)
            _historyEmpty()
          else
            for (final record in records) _historyRecord(record),
          const Divider(height: 1, color: _line),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 13),
            child: Row(
              children: [
                Icon(Icons.phone_android, size: 15, color: _muted),
                SizedBox(width: 7),
                Text(
                  'Your history is private and stored only on this device.',
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyEmpty() {
    final hasRecords = _records.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 12),
      child: Center(
        child: Column(
          children: [
            CircleAvatar(
              radius: 27,
              backgroundColor: _greenSoft,
              child: Icon(
                hasRecords ? Icons.search : Icons.format_paint,
                color: _green,
                size: 25,
              ),
            ),
            const SizedBox(height: 13),
            Text(
              hasRecords ? 'No matching rooms' : 'A fresh coat starts here.',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              hasRecords
                  ? 'Try another room name or change your filter.'
                  : 'Save your first wall estimate and it’ll show up here.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
            if (!hasRecords) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _navigate(_Page.calculator),
                icon: const Icon(Icons.arrow_forward, size: 17),
                label: const Text('Calculate your first wall'),
                style: FilledButton.styleFrom(backgroundColor: _green),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _historyRecord(PaintCalculation record) {
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;
    return Container(
      constraints: const BoxConstraints(minHeight: 82),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEFF0EC))),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF3EB),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.meeting_room_outlined,
              color: _green,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (compact) ...[
                  Text(
                    record.room,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _formatDate(record.date!),
                    style: const TextStyle(color: _muted, fontSize: 10),
                  ),
                ] else
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          record.room,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _formatDate(record.date!),
                        style: const TextStyle(color: _muted, fontSize: 10),
                      ),
                    ],
                  ),
                const SizedBox(height: 6),
                Text(
                  '${_format(record.width)} × ${_format(record.height)} m  ·  '
                  '${_format(record.area)} m²  ·  '
                  '${record.coats} ${record.coats == 1 ? 'coat' : 'coats'}',
                  style: const TextStyle(color: _muted, fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${_format(record.liters)} L',
                style: const TextStyle(
                  color: _green,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              const Text(
                'estimated',
                style: TextStyle(color: _muted, fontSize: 9),
              ),
            ],
          ),
          IconButton(
            key: ValueKey('delete-${record.id}'),
            tooltip: 'Delete ${record.room} calculation',
            onPressed: () => _removeRecord(record),
            icon: const Icon(Icons.delete_outline, size: 18),
            color: const Color(0xFFA1A79E),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1180),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Container(
            height: 50,
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: _line)),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Text(
                    '◌  A little less guesswork. A lot more color.',
                    style: TextStyle(color: _muted, fontSize: 10),
                  ),
                ),
                Text(
                  'Paint estimates, made simple.',
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = const EdgeInsets.all(20)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: _paper,
        border: Border.all(color: const Color(0xFFECEEE8)),
        borderRadius: BorderRadius.circular(13),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08313C2B),
            blurRadius: 22,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _PanelTitle extends StatelessWidget {
  const _PanelTitle({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFEDF3EC),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: _green),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: const TextStyle(
              color: _muted,
              fontSize: 9,
              letterSpacing: 1,
            ),
          ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF444B43),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 20, height: 1, color: const Color(0xFF88A48D)),
        const SizedBox(width: 9),
        Text(
          text,
          style: const TextStyle(
            color: _muted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }
}

class _ResultBadge extends StatelessWidget {
  const _ResultBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x1AFFFFFF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        children: [
          Icon(Icons.water_drop_outlined, color: Color(0xFFE7F0E4), size: 14),
          SizedBox(width: 4),
          Text(
            'PAINT NEEDED',
            style: TextStyle(
              color: Color(0xFFE7F0E4),
              fontSize: 8,
              letterSpacing: .5,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    this.highlighted = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 94),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlighted ? const Color(0xFFF0F4ED) : _paper,
        border: Border.all(
          color: highlighted
              ? const Color(0xFFDFE9DD)
              : const Color(0xFFEBECE5),
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: highlighted ? _green : const Color(0xFFEDF2E9),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              icon,
              color: highlighted ? Colors.white : const Color(0xFF69836B),
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 10),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF30382F),
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {required this.error});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            error ? Icons.error_outline : Icons.check_circle_outline,
            size: 16,
            color: error ? const Color(0xFFA64336) : _green,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: error ? const Color(0xFFA64336) : _green,
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _format(double value) {
  if (!value.isFinite) return '—';
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}
