import 'package:flutter/material.dart';
import 'services/islamic_api.dart';

const ink = Color(0xFF173B35);
const green = Color(0xFF176B52);
const mint = Color(0xFFEAF4EF);
const gold = Color(0xFFD7A94B);
const hijriMonths = [
  'Muharram', 'Safar', 'Rabiul Awal', 'Rabiul Akhir',
  'Jumadil Awal', 'Jumadil Akhir', 'Rajab', "Sya'ban",
  'Ramadan', 'Syawal', 'Dzulqa’dah', 'Dzulhijjah',
];
const gregorianMonths = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];
const weekdays = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];

void main() => runApp(const AgamakuApp());

class AgamakuApp extends StatelessWidget {
  const AgamakuApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Agamaku',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: green),
      scaffoldBackgroundColor: const Color(0xFFF8FAF8),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFF8FAF8), foregroundColor: ink),
    ),
    home: const AppShell(),
  );
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final api = IslamicApi();
  int index = 0;
  final visited = <int>{0};

  @override
  void dispose() {
    api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(bottom: false, child: IndexedStack(
      index: index,
      children: [
        HomeScreen(api: api),
        if (visited.contains(1)) CalendarScreen(api: api) else const SizedBox.shrink(),
        if (visited.contains(2)) FastingScreen(api: api) else const SizedBox.shrink(),
      ],
    )),
    bottomNavigationBar: NavigationBar(
      selectedIndex: index,
      onDestinationSelected: (value) => setState(() { index = value; visited.add(value); }),
      backgroundColor: Colors.white,
      indicatorColor: mint,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Beranda'),
        NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month_rounded), label: 'Kalender'),
        NavigationDestination(icon: Icon(Icons.nightlight_outlined), selectedIcon: Icon(Icons.nightlight_round), label: 'Puasa'),
      ],
    ),
  );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api});
  final IslamicApi api;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<City> cities = [];
  City? city;
  List<PrayerDay> schedules = [];
  HijriToday? hijri;
  late DateTime selectedDate;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    selectedDate = DateUtils.dateOnly(widget.api.today);
    _load();
  }

  String? hijriError;
  int _request = 0;

  Future<void> _load() async {
    final request = ++_request;
    final date = selectedDate;
    setState(() { loading = true; error = null; hijri = null; hijriError = null; schedules = []; });
    final calendarTask = () async {
      try {
        final value = await widget.api.getHijriForDate(date);
        if (mounted && request == _request) setState(() => hijri = value);
      } catch (e) {
        if (mounted && request == _request) setState(() => hijriError = friendlyError(e));
      }
    }();
    try {
      final loadedCities = await widget.api.getCities();
      final jakarta = loadedCities.where((c) => c.name.toUpperCase().contains('JAKARTA'));
      final selected = city ?? (jakarta.isNotEmpty ? jakarta.first : loadedCities.first);
      if (!mounted || request != _request) return;
      setState(() { cities = loadedCities; city = selected; });
      final data = await widget.api.prayerForDates(selected, {date});
      if (mounted && request == _request) setState(() => schedules = data);
    } catch (e) {
      if (mounted && request == _request) setState(() => error = friendlyError(e));
    } finally {
      await calendarTask;
      if (mounted && request == _request) setState(() => loading = false);
    }
  }

  Future<void> _changeCity(City? value) async {
    if (value == null) return;
    setState(() => city = value);
    await _load();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: widget.api.firstDate,
      lastDate: widget.api.lastDate,
      helpText: 'Pilih tanggal jadwal salat',
    );
    if (!mounted || picked == null || !widget.api.allowsDate(picked)) return;
    setState(() { selectedDate = DateTime(picked.year, picked.month, picked.day); });
    await _load();
  }

  void _moveDay(int amount) {
    final next = DateTime(selectedDate.year, selectedDate.month, selectedDate.day + amount);
    if (!widget.api.allowsDate(next)) return;
    setState(() { selectedDate = next; });
    _load();
  }

  PrayerDay? get selectedSchedule {
    for (final item in schedules) {
      if (item.date.year == selectedDate.year &&
          item.date.month == selectedDate.month &&
          item.date.day == selectedDate.day) return item;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final selectedIsToday = sameDate(selectedDate, now);
    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 10),
              child: Row(children: [
                Container(
                  width: 46, height: 46,
                  decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(15)),
                  child: const Icon(Icons.mosque_rounded, color: green, size: 27),
                ),
                const SizedBox(width: 12),
                const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Agamaku', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: ink)),
                  Text('Temani ibadah setiap hari', style: TextStyle(color: Colors.black54, fontSize: 12)),
                ]),
                const Spacer(),
                IconButton(onPressed: loading ? null : _load, tooltip: 'Muat ulang', icon: const Icon(Icons.refresh_rounded, color: ink)),
              ]),
            ),
          ),
          SliverToBoxAdapter(child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: _dateHero(selectedDate, hijri),
          )),
          if (cities.isNotEmpty)
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: DropdownButtonFormField<City>(
                value: city,
                isExpanded: true,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.location_on_outlined, color: green),
                  labelText: 'Lokasi jadwal salat',
                  filled: true, fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
                items: cities.map((c) => DropdownMenuItem(value: c, child: Text(c.label, overflow: TextOverflow.ellipsis))).toList(),
                onChanged: loading ? null : _changeCity,
              ),
            )),
          SliverToBoxAdapter(child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFE9EFEB))),
              child: Row(children: [
                IconButton(
                  tooltip: 'Hari sebelumnya',
                  onPressed: loading || !selectedDate.isAfter(widget.api.firstDate) ? null : () => _moveDay(-1),
                  icon: const Icon(Icons.chevron_left_rounded, color: green),
                ),
                Expanded(child: InkWell(
                  onTap: loading ? null : _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Column(children: [
                      Text(indonesianWeekday(selectedDate), style: const TextStyle(color: green, fontWeight: FontWeight.w800, fontSize: 12)),
                      const SizedBox(height: 3),
                      Text(
                        selectedDate.day.toString() + ' ' + gregorianMonths[selectedDate.month - 1] + ' ' + selectedDate.year.toString(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text('Hingga 31 Desember ${widget.api.lastDate.year}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.black45, fontSize: 10)),
                    ]),
                  ),
                )),
                IconButton(
                  tooltip: 'Hari berikutnya',
                  onPressed: loading || !selectedDate.isBefore(widget.api.lastDate) ? null : () => _moveDay(1),
                  icon: const Icon(Icons.chevron_right_rounded, color: green),
                ),
                IconButton(
                  tooltip: 'Pilih tanggal',
                  onPressed: loading ? null : _pickDate,
                  icon: const Icon(Icons.calendar_month_rounded, color: green),
                ),
              ]),
            ),
          )),
          SliverToBoxAdapter(child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
            child: Row(children: [
              Expanded(child: Text(
                selectedIsToday ? 'Jadwal salat hari ini' : 'Jadwal salat pilihan',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink),
              )),
              if (city != null) Flexible(child: Text(city!.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.black54))),
            ]),
          )),
          SliverToBoxAdapter(child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 10),
            child: Text(selectedSchedule?.fromEquran == true ? 'Sumber jadwal: EQuran' : 'Sumber jadwal: ' + widget.api.prayerSource, style: const TextStyle(color: Colors.black54, fontSize: 11)),
          )),
          if (loading)
            const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: green))))
          else if (error != null)
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: ErrorPanel(message: error!, onRetry: _load),
            ))
          else if (selectedSchedule != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              sliver: SliverList(delegate: SliverChildListDelegate(prayerRows(selectedSchedule!))),
            )
          else
            const SliverToBoxAdapter(child: Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 30),
              child: EmptyPanel(message: 'API tidak menyediakan jadwal untuk tanggal ini. Pilih tanggal lain atau periksa ketersediaan data kota.'),
            )),
        ],
      ),
    );
  }

  Widget _dateHero(DateTime now, HijriToday? date) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFF174D3E), Color(0xFF26775B)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      borderRadius: BorderRadius.circular(26),
      boxShadow: const [BoxShadow(color: Color(0x24174D3E), blurRadius: 18, offset: Offset(0, 8))],
    ),
    child: Stack(children: [
      Positioned(right: -12, top: -22, child: Icon(Icons.nightlight_round, size: 110, color: Colors.white.withOpacity(.08))),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(sameDate(now, DateTime.now()) ? 'ASSALAMUALAIKUM' : indonesianWeekday(now).toUpperCase(), style: TextStyle(color: Color(0xFFD6E9DF), fontSize: 10, letterSpacing: 1.7, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Text(now.day.toString() + ' ' + gregorianMonths[now.month - 1] + ' ' + now.year.toString(),
          style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(
          date == null ? (hijriError != null ? 'Tanggal Hijriah tidak tersedia' : 'Memuat tanggal Hijriah...') : date.day.toString() + ' ' + date.monthName + ' ' + date.year.toString() + ' H',
          style: const TextStyle(color: Color(0xFFE4C783), fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: Colors.white.withOpacity(.13), borderRadius: BorderRadius.circular(30)),
          child: const Text('Niat baik, ibadah lebih terarah', style: TextStyle(color: Colors.white, fontSize: 11)),
        ),
      ]),
    ]),
  );
}
class PrayerItem {
  const PrayerItem(this.name, this.time, this.icon);
  final String name, time;
  final IconData icon;
}

List<Widget> prayerRows(PrayerDay day) {
  final items = [
    PrayerItem('Imsak', day.imsak, Icons.nightlight_outlined),
    PrayerItem('Subuh', day.subuh, Icons.wb_twilight_rounded),
    PrayerItem('Terbit', day.terbit, Icons.wb_sunny_outlined),
    PrayerItem('Dhuha', day.dhuha, Icons.sunny),
    PrayerItem('Zuhur', day.dzuhur, Icons.light_mode_outlined),
    PrayerItem('Asar', day.ashar, Icons.wb_cloudy_outlined),
    PrayerItem('Maghrib', day.maghrib, Icons.wb_twilight),
    PrayerItem('Isya', day.isya, Icons.nights_stay_outlined),
  ];
  return items.map((item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE9EFEB)),
      ),
      child: Row(children: [
        Icon(item.icon, color: Colors.black45, size: 21),
        const SizedBox(width: 13),
        Expanded(child: Text(item.name, style: TextStyle(fontWeight: FontWeight.w600, color: ink))),
        Text(item.time, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink)),
      ]),
    );
  }).toList();
}

Future<int?> _pickHijriYear(BuildContext context, String title, int current, int last) {
  final form = GlobalKey<FormState>();
  var input = current.toString();
  return showDialog<int>(
    context: context,
    builder: (dialog) {
      void submit() {
        if (form.currentState!.validate()) Navigator.pop(dialog, int.parse(input));
      }
      return AlertDialog(
        title: Text(title),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: input,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Tahun Hijriah',
              helperText: '$minHijriYear–$last H',
            ),
            onChanged: (value) => input = value.trim(),
            onFieldSubmitted: (_) => submit(),
            validator: (value) {
              final year = int.tryParse(value?.trim() ?? '');
              if (year == null || year < minHijriYear || year > last) {
                return 'Pilih tahun $minHijriYear–$last H.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Batal')),
          FilledButton(onPressed: submit, child: const Text('Tampilkan')),
        ],
      );
    },
  );
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.api});
  final IslamicApi api;
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  int year = 1448;
  HijriLimit? limit;
  int month = 1;
  List<HijriDay> days = [];
  HijriDay? selectedDay;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _jumpToday();
  }

  Future<void> _loadMonth({bool selectToday = false}) async {
    setState(() { loading = true; error = null; selectedDay = null; days = []; });
    try {
      final result = await widget.api.getHijriMonth(year, month);
      if (!mounted) return;
      HijriDay? selection;
      if (selectToday) {
        for (final day in result) {
          if (sameDate(day.gregorianDate, DateTime.now())) {
            selection = day;
            break;
          }
        }
      }
      selection ??= result.isNotEmpty ? result.first : null;
      setState(() {
        days = result;
        selectedDay = selection;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = friendlyError(e); loading = false; });
    }
  }

  void _moveMonth(int change) {
    var next = month + change;
    var nextYear = year;
    if (next < 1) { next = 12; nextYear--; }
    if (next > 12) { next = 1; nextYear++; }
    if (limit?.allows(nextYear, next) != true) return;
    setState(() { month = next; year = nextYear; selectedDay = null; });
    _loadMonth();
  }

  Future<void> _chooseYear() async {
    final end = limit;
    if (end == null) return;
    final chosen = await _pickHijriYear(context, 'Pilih tahun Hijriah', year, end.year);
    if (!mounted || chosen == null || chosen == year) return;
    setState(() {
      year = chosen;
      if (month > end.monthsIn(year)) month = end.monthsIn(year);
    });
    await _loadMonth();
  }

  Future<void> _jumpToday() async {
    try {
      setState(() { loading = true; error = null; });
      final end = await widget.api.hijriLimit();
      final today = await widget.api.getHijriToday();
      if (!mounted) return;
      setState(() { limit = end; year = today.year; month = today.month; });
      await _loadMonth(selectToday: true);
    } catch (e) {
      if (!mounted) return;
      setState(() { loading = false; error = friendlyError(e); });
    }
  }

  String _weekday(HijriDay day) =>
      day.weekday.isNotEmpty ? day.weekday : indonesianWeekday(day.gregorianDate);

  @override
  Widget build(BuildContext context) {
    final offset = days.isEmpty ? 0 : days.first.gregorianDate.weekday % 7;
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Kalender Hijriah', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 4),
          Text('Pilih tanggal hingga 31 Desember ${widget.api.lastDate.year}.', style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: loading ? null : _jumpToday,
              icon: const Icon(Icons.today_rounded, size: 17),
              label: const Text('Kembali ke hari ini'),
            ),
          ),
        ]),
      )),
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: Card(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Color(0xFFE9EFEB))),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Row(children: [
                IconButton(onPressed: loading || limit == null || (year == minHijriYear && month == 1) ? null : () => _moveMonth(-1), icon: const Icon(Icons.chevron_left_rounded)),
                Expanded(child: Column(children: [
                  DropdownButton<int>(
                    value: month,
                    underline: const SizedBox.shrink(),
                    isExpanded: true,
                    alignment: Alignment.center,
                    items: List.generate(limit?.monthsIn(year) ?? 12, (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Center(child: Text(hijriMonths[i], style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink))),
                    )),
                    onChanged: loading || limit == null ? null : (value) {
                      if (value == null) return;
                      setState(() { month = value; selectedDay = null; });
                      _loadMonth();
                    },
                  ),
                  TextButton(
                    onPressed: loading || limit == null ? null : _chooseYear,
                    child: Text(year.toString() + ' H · Ubah tahun', style: const TextStyle(color: green, fontWeight: FontWeight.w700)),
                  ),
                ])),
                IconButton(onPressed: loading || limit == null || (year == limit!.year && month == limit!.month) ? null : () => _moveMonth(1), icon: const Icon(Icons.chevron_right_rounded)),
              ]),
              const SizedBox(height: 8),
              Row(children: weekdays.map((day) => Expanded(child: Center(
                child: Text(day, style: TextStyle(color: day == 'Jum' ? green : Colors.black54, fontSize: 11, fontWeight: FontWeight.w700)),
              ))).toList()),
              const SizedBox(height: 8),
              if (loading)
                const Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator(color: green))
              else if (error != null)
                ErrorPanel(message: error!, onRetry: limit == null ? _jumpToday : _loadMonth)
              else if (days.isEmpty)
                const EmptyPanel(message: 'Tidak ada data tanggal untuk bulan dan tahun ini.')
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: offset + days.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7, mainAxisSpacing: 7, crossAxisSpacing: 4, childAspectRatio: .78,
                  ),
                  itemBuilder: (context, index) {
                    if (index < offset) return const SizedBox.shrink();
                    final day = days[index - offset];
                    final today = sameDate(day.gregorianDate, DateTime.now());
                    final selected = selectedDay != null &&
                        sameDate(day.gregorianDate, selectedDay!.gregorianDate);
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => selectedDay = day),
                      child: Container(
                        decoration: BoxDecoration(
                          color: selected ? green : (today ? mint : (day.gregorianDate.weekday == DateTime.friday ? const Color(0xFFF4F8F5) : Colors.transparent)),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: selected ? green : (today ? const Color(0xFFBBD8C9) : Colors.transparent)),
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(day.hijriDay.toString(), style: TextStyle(
                            color: selected ? Colors.white : ink,
                            fontSize: 15, fontWeight: FontWeight.w800,
                          )),
                          const SizedBox(height: 3),
                          Text(day.gregorianDate.day.toString(), style: TextStyle(
                            color: selected ? Colors.white70 : Colors.black45,
                            fontSize: 10,
                          )),
                        ]),
                      ),
                    );
                  },
                ),
            ]),
          ),
        ),
      )),
      if (!loading && error == null && selectedDay != null)
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFBBD8C9))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('DETAIL TANGGAL', style: TextStyle(color: green, fontSize: 10, letterSpacing: 1.3, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                _weekday(selectedDay!) + ', ' + selectedDay!.hijriDay.toString() + ' ' +
                hijriMonths[(selectedDay!.hijriMonth > 0 ? selectedDay!.hijriMonth : month) - 1] +
                ' ' + (selectedDay!.hijriYear > 0 ? selectedDay!.hijriYear : year).toString() + ' H',
                style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              Text(
                selectedDay!.gregorianDate.day.toString() + ' ' +
                gregorianMonths[selectedDay!.gregorianDate.month - 1] + ' ' +
                selectedDay!.gregorianDate.year.toString() + ' M',
                style: const TextStyle(color: Colors.black54, fontSize: 13),
              ),
              const SizedBox(height: 5),
              Text(
                'Hari: ' + _weekday(selectedDay!) + '  ·  Tahun Hijriah: ' +
                (selectedDay!.hijriYear > 0 ? selectedDay!.hijriYear : year).toString() +
                '  ·  Tahun Masehi: ' + selectedDay!.gregorianDate.year.toString(),
                style: const TextStyle(color: green, fontSize: 11, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(selectedDay!.source == 'mabims' ? 'Sumber: tabel MABIMS' : selectedDay!.source.isEmpty ? 'Sumber: MABIMS' : 'Sumber: estimasi/perhitungan MABIMS', style: const TextStyle(color: Colors.black54, fontSize: 11)),
            ]),
          ),
        )),
      const SliverToBoxAdapter(child: Padding(
        padding: EdgeInsets.fromLTRB(22, 0, 22, 30),
        child: Text('Angka besar menunjukkan tanggal Hijriah, sedangkan angka kecil menunjukkan tanggal Masehi. Kalender MABIMS dapat menghitung tahun di luar tabel yang tersedia; tanggal hari besar tetap perlu mengikuti pengumuman resmi Kementerian Agama.', style: TextStyle(color: Colors.black54, height: 1.5, fontSize: 11)),
      )),
    ]);
  }
}
class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key, required this.api});
  final IslamicApi api;
  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  List<City> cities = [];
  City? city;
  List<HijriDay> days = [];
  RamadanSchedule? schedule;
  late int hijriYear;
  HijriLimit? limit;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    final current = ramadanYears[widget.api.today.year];
    hijriYear = current ?? 0;
    _load(currentYear: current == null);
  }

  Future<void> _selectRamadan(int year) async {
    if (limit?.allows(year, 9) != true) return;
    if (loading || (year == hijriYear && error == null && schedule?.warning == null && days.isNotEmpty)) return;
    setState(() => hijriYear = year);
    await _load();
  }

  Future<void> _load({bool currentYear = false}) async {
    if (!mounted) return;
    setState(() { loading = true; error = null; days = []; schedule = null; });
    try {
      final end = await widget.api.hijriLimit();
      if (!mounted) return;
      setState(() => limit = end);
      final targetYear = (currentYear || hijriYear == 0) ? (await widget.api.getHijriToday()).year : hijriYear;
      if (!end.allows(targetYear, 9)) throw StateError('Tahun Ramadan di luar rentang jadwal.');
      final ramadan = await widget.api.getHijriMonth(targetYear, 9);
      if (!mounted) return;
      setState(() { hijriYear = targetYear; days = ramadan; });
      if (ramadan.isEmpty) {
        setState(() => loading = false);
        return;
      }
      final loadedCities = cities.isEmpty ? await widget.api.getCities() : cities;
      final jakarta = loadedCities.where((c) => c.name.toUpperCase().contains('JAKARTA'));
      final selected = city ?? (jakarta.isNotEmpty ? jakarta.first : loadedCities.first);
      if (!mounted) return;
      setState(() { cities = loadedCities; city = selected; });
      final data = await widget.api.getRamadanSchedule(selected, ramadan);
      if (!mounted) return;
      setState(() { schedule = data; error = data.warning; loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = friendlyError(e); loading = false; });
    }
  }

  Future<void> _changeCity(City? value) async {
    if (value == null) return;
    setState(() { city = value; });
    await _load();
  }

  Future<void> _chooseYear() async {
    final end = limit;
    if (end == null) return;
    final chosen = await _pickHijriYear(context, 'Pilih tahun Ramadan', hijriYear, end.lastRamadan);
    if (mounted && chosen != null) await _selectRamadan(chosen);
  }

  Future<void> _jumpCurrentRamadan() async {
    await _load(currentYear: true);
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(slivers: [
    const SliverToBoxAdapter(child: Padding(
      padding: EdgeInsets.fromLTRB(22, 26, 22, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Jadwal Puasa', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: ink)),
        SizedBox(height: 4),
        Text('Pilih tahun untuk melihat waktu imsak, Subuh, dan berbuka.', style: TextStyle(color: Colors.black54)),
      ]),
    )),
    SliverToBoxAdapter(child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Wrap(spacing: 10, runSpacing: 4, children: [
        for (final period in ramadanYears.entries.where((e) => e.key <= widget.api.lastDate.year && limit?.allows(e.value, 9) == true))
          ChoiceChip(
            label: Text('${period.key} · ${period.value} H'),
            selected: hijriYear == period.value,
            selectedColor: mint,
            onSelected: loading ? null : (_) => _selectRamadan(period.value),
          ),
      ]),
    )),
    SliverToBoxAdapter(child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF214E43), Color(0xFF367B61)]),
          borderRadius: BorderRadius.circular(23),
        ),
        child: Row(children: [
          IconButton(
            tooltip: 'Tahun sebelumnya',
            onPressed: loading || limit == null || hijriYear <= minHijriYear ? null : () => _selectRamadan(hijriYear - 1),
            icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
          ),
          const Icon(Icons.nightlight_round, color: gold, size: 32),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(hijriYear == 0 ? 'Ramadan' : 'Ramadan $hijriYear H', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: 3),
            Text('Hingga 31 Desember ${widget.api.lastDate.year}', style: const TextStyle(color: Colors.white70, fontSize: 10)),
          ])),
          IconButton(
            tooltip: 'Pilih tahun',
            onPressed: loading || limit == null ? null : _chooseYear,
            icon: const Icon(Icons.edit_calendar_rounded, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Tahun berikutnya',
            onPressed: loading || limit == null || hijriYear == 0 || hijriYear >= limit!.lastRamadan ? null : () => _selectRamadan(hijriYear + 1),
            icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ),
        ]),
      ),
    )),
    SliverToBoxAdapter(child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: loading ? null : _jumpCurrentRamadan,
          icon: const Icon(Icons.today_rounded, size: 17),
          label: const Text('Tahun Hijriah saat ini'),
        ),
      ),
    )),
    if (cities.isNotEmpty)
      SliverToBoxAdapter(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: DropdownButtonFormField<City>(
          value: city,
          isExpanded: true,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.location_on_outlined, color: green),
            labelText: 'Lokasi',
            filled: true, fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
          items: cities.map((c) => DropdownMenuItem(value: c, child: Text(c.label, overflow: TextOverflow.ellipsis))).toList(),
          onChanged: loading ? null : _changeCity,
        ),
      )),
    if (hijriYear == 1448 && widget.api.today.year <= 2027)
      const SliverToBoxAdapter(child: Padding(
        padding: EdgeInsets.fromLTRB(22, 4, 22, 12),
        child: Text('Jadwal 2027 masih bersifat perkiraan. Ikuti penetapan awal Ramadan oleh Kementerian Agama.',
          style: TextStyle(color: Colors.black54, fontSize: 12)),
      )),
    if (error != null && !loading)
      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(20), child: ErrorPanel(message: error!, onRetry: _load))),
    if (loading)
      const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(35), child: Center(child: CircularProgressIndicator(color: green))))
    else if (days.isEmpty && error == null)
      const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(20), child: EmptyPanel(message: 'Tidak ada data Ramadan untuk tahun ini dari API kalender.')))
    else
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        sliver: SliverList(delegate: SliverChildBuilderDelegate((context, index) {
          final day = days[index];
          final prayer = schedule?.times[day.gregorianDate];
          final today = sameDate(day.gregorianDate, DateTime.now());
          final weekday = day.weekday.isNotEmpty ? day.weekday : indonesianWeekday(day.gregorianDate);
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: today ? mint : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: today ? const Color(0xFFBBD8C9) : const Color(0xFFE9EFEB)),
            ),
            child: Column(children: [
              Row(children: [
                Container(
                  width: 38, height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: today ? green : mint, borderRadius: BorderRadius.circular(12)),
                  child: Text(day.hijriDay.toString(), style: TextStyle(color: today ? Colors.white : green, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(weekday + ', ' + day.hijriDay.toString() + ' Ramadan ' + hijriYear.toString(),
                    style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
                  Text(day.gregorianDate.day.toString() + ' ' + gregorianMonths[day.gregorianDate.month - 1] + ' ' + day.gregorianDate.year.toString(),
                    style: const TextStyle(color: Colors.black54, fontSize: 11)),
                ])),
                if (today) const Text('Hari ini', style: TextStyle(color: green, fontSize: 10, fontWeight: FontWeight.w800)),
              ]),
              const Divider(height: 22),
              Row(children: [
                Expanded(child: fastingTime(Icons.wb_twilight_rounded, 'Imsak', prayer?.imsak ?? '--:--')),
                Container(width: 1, height: 34, color: const Color(0xFFE5ECE7)),
                Expanded(child: fastingTime(Icons.wb_sunny_outlined, 'Subuh', prayer?.subuh ?? '--:--')),
                Container(width: 1, height: 34, color: const Color(0xFFE5ECE7)),
                Expanded(child: fastingTime(Icons.wb_twilight, 'Berbuka', prayer?.maghrib ?? '--:--')),
              ]),
              if (schedule?.equranDates.contains(day.gregorianDate) ?? false)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Sumber waktu: EQuran', style: TextStyle(color: green, fontSize: 11)),
                ),
              if (prayer == null || prayer.imsak == '--:--' || prayer.subuh == '--:--' || prayer.maghrib == '--:--')
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('Jadwal waktu untuk tanggal ini belum tersedia dari API.', style: TextStyle(color: Colors.black45, fontSize: 10)),
                ),
            ]),
          );
        }, childCount: days.length)),
      ),
    SliverToBoxAdapter(child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
      child: Text('Tanggal Ramadan: MABIMS. Sumber utama waktu ibadah: ' + widget.api.prayerSource + '. Jadwal tambahan dari EQuran ditandai pada tanggal terkait.', style: const TextStyle(color: Colors.black54, fontSize: 11, height: 1.5)),
    )),
  ]);

  Widget fastingTime(IconData icon, String label, String time) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, color: green, size: 19),
      const SizedBox(width: 8),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: Colors.black54, fontSize: 10)),
        Text(time, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w800)),
      ]),
    ],
  ));
}
class ErrorPanel extends StatelessWidget {
  const ErrorPanel({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: const Color(0xFFFFF4E7), borderRadius: BorderRadius.circular(18)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.info_outline_rounded, color: Color(0xFF9A641D)),
      const SizedBox(width: 10),
      Expanded(child: Text(message, style: const TextStyle(color: Color(0xFF74501E), height: 1.4, fontSize: 12))),
      IconButton(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded, color: Color(0xFF9A641D))),
    ]),
  );
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({super.key, required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
    child: Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
  );
}

String friendlyError(Object error) {
  final message = error.toString().replaceFirst('Exception: ', '').replaceFirst('Bad state: ', '');
  if (message.contains('API key belum dipasang')) {
    return 'API key belum dipasang. Buat key API Indonesia, lalu jalankan aplikasi menggunakan perintah --dart-define yang ada di README.md.';
  }
  if (message.contains('TimeoutException')) return 'API terlalu lama merespons. Coba lagi.';
  if (message.contains('SocketException') || message.contains('Failed host lookup') || message.contains('ClientException')) {
    return 'Tidak dapat terhubung ke internet. Periksa koneksi lalu coba lagi.';
  }
  return message;
}

String indonesianWeekday(DateTime date) {
  const names = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  return names[date.weekday - 1];
}

String dateKey(DateTime date) => date.year.toString().padLeft(4, '0') + '-' +
  date.month.toString().padLeft(2, '0') + '-' + date.day.toString().padLeft(2, '0');

bool sameDate(DateTime a, DateTime b) =>
  a.year == b.year && a.month == b.month && a.day == b.day;