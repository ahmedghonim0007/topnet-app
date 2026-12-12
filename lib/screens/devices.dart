import 'package:flutter/material.dart';
import 'package:hasatelnet/format.dart';
import 'package:hasatelnet/models.dart';
import 'package:hasatelnet/router/parental.dart';
import 'package:hasatelnet/router/router_api.dart';
import 'package:hasatelnet/store.dart';
import 'package:hasatelnet/theme.dart';
import 'package:hasatelnet/widgets/ui.dart';

class DevicesTab extends StatefulWidget {
  final AppState state;
  const DevicesTab({super.key, required this.state});

  @override
  State<DevicesTab> createState() => _DevicesTabState();
}

class _DevicesTabState extends State<DevicesTab> {
  bool _loading = true;
  String? _error;
  List<String> _log = const [];
  List<RouterDevice> _devices = const [];
  String? _busyMac;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = widget.state.routerApi();
    try {
      final devices = await api.devices();
      if (!mounted) return;
      setState(() {
        _devices = devices;
        _loading = false;
      });
    } on RouterException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _log = e.log;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'مش قادر أقرا الأجهزة من الراوتر: $e';
        _log = const [];
        _loading = false;
      });
    } finally {
      api.dispose();
    }
  }

  Future<void> _toggle(RouterDevice device) async {
    final block = !device.blocked;
    setState(() => _busyMac = device.mac);
    final api = widget.state.routerApi();
    try {
      final result = await api.setBlocked(device.mac, block);
      if (!mounted) return;
      showSnack(context, result.message,
          color: result.confirmed ? AppColors.surfaceHigh : AppColors.surfaceHigh);
      if (!result.confirmed && result.log.isNotEmpty) {
        showDetailsSheet(context, 'تفاصيل محاولة الحظر', result.log);
      }
      await _load();
    } catch (e) {
      if (!mounted) return;
      showSnack(context, 'فشل الحظر: $e');
    } finally {
      api.dispose();
      if (mounted) setState(() => _busyMac = null);
    }
  }

  Future<void> _schedule(RouterDevice device) async {
    final days = <int>{1, 2, 3, 4, 5, 6, 7};
    var start = const TimeOfDay(hour: 0, minute: 0);
    var end = const TimeOfDay(hour: 23, minute: 59);
    var ban = !device.blocked;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('حظر بجدول — ${device.displayName}', style: kH2),
              const SizedBox(height: 4),
              Text(ltr(device.mac),
                  textDirection: TextDirection.ltr,
                  style: kMuted.copyWith(fontSize: 12, letterSpacing: 0.4)),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(child: Text('حظر النت عن الجهاز', style: kBody)),
                  Switch(
                    value: ban,
                    activeColor: AppColors.cyan,
                    onChanged: (v) => setSheet(() => ban = v),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('الأيام', style: kMuted),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in dayNames.keys)
                    FilterChip(
                      label: Text(dayNames[d]!,
                          style: const TextStyle(fontFamily: 'Almarai', fontSize: 12)),
                      selected: days.contains(d),
                      onSelected: (on) => setSheet(() {
                        if (on) {
                          days.add(d);
                        } else {
                          days.remove(d);
                        }
                      }),
                      selectedColor: AppColors.cyan.withOpacity(0.25),
                      backgroundColor: AppColors.surfaceHigh,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: start);
                        if (t != null) setSheet(() => start = t);
                      },
                      icon: const Icon(Icons.schedule, size: 16, color: AppColors.cyan),
                      label: Text('من ${start.format(context)}',
                          style: const TextStyle(fontFamily: 'Almarai', fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: end);
                        if (t != null) setSheet(() => end = t);
                      },
                      icon: const Icon(Icons.schedule, size: 16, color: AppColors.cyan),
                      label: Text('لـ ${end.format(context)}',
                          style: const TextStyle(fontFamily: 'Almarai', fontSize: 12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'طبّق على الراوتر',
                icon: Icons.shield_outlined,
                onPressed: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ),
      ),
    );
    if (saved != true || !mounted) return;
    setState(() => _busyMac = device.mac);
    final api = widget.state.routerApi();
    try {
      final result = await api.setBan(BanRequest(
        mac: device.mac,
        label: device.displayName,
        ban: ban,
        days: days.isEmpty ? const {1, 2, 3, 4, 5, 6, 7} : days,
        startMinutes: start.hour * 60 + start.minute,
        endMinutes: end.hour * 60 + end.minute,
      ));
      if (!mounted) return;
      showSnack(context, result.message);
      if (!result.confirmed && result.log.isNotEmpty) {
        showDetailsSheet(context, 'تفاصيل محاولة الحظر', result.log);
      }
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, 'فشل الحظر: $e');
    } finally {
      api.dispose();
      if (mounted) setState(() => _busyMac = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = widget.state.isAdmin;
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.cyan,
      backgroundColor: AppColors.surface,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Row(
            children: [
              const Expanded(child: Text('المتصلين بالشبكة دلوقتي', style: kH1)),
              IconButton(
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh, color: AppColors.cyan),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'الأجهزة دي جاية من الراوتر نفسه (${widget.state.home?.router.host ?? '192.168.1.1'}).',
            style: kMuted,
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator(color: AppColors.cyan)),
            )
          else if (_error != null)
            SectionCard(
              child: Column(
                children: [
                  const Icon(Icons.wifi_off_rounded, size: 36, color: AppColors.amber),
                  const SizedBox(height: 10),
                  const Text('مش قادر أوصل للراوتر', style: kH2, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Text(_error!, style: kMuted, textAlign: TextAlign.center),
                  const SizedBox(height: 14),
                  PrimaryButton(label: 'جرّب تاني', icon: Icons.refresh, onPressed: _load),
                  if (_log.isNotEmpty)
                    TextButton(
                      onPressed: () => showDetailsSheet(context, 'اللي حصل بالظبط', _log),
                      child: const Text('تفاصيل المحاولة',
                          style: TextStyle(fontFamily: 'Almarai', color: AppColors.cyan)),
                    ),
                ],
              ),
            )
          else if (_devices.isEmpty)
            const EmptyState(
              icon: Icons.devices_other,
              title: 'مفيش أجهزة متصلة',
              subtitle: 'لو في أجهزة على الواي فاي، جرّب تحديث الصفحة.',
            )
          else ...[
            SectionCard(
              title: _devices.length == 1 ? 'جهاز واحد' : '${_devices.length} أجهزة',
              trailing: Pill(
                text: '${_devices.where((d) => d.blocked).length} محظور',
                color: _devices.any((d) => d.blocked) ? AppColors.red : AppColors.green,
              ),
              child: Column(
                children: [
                  for (final d in _devices)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _DeviceRow(
                        device: d,
                        admin: admin,
                        busy: _busyMac == d.mac,
                        onToggle: admin ? () => _toggle(d) : null,
                        onSchedule: admin ? () => _schedule(d) : null,
                      ),
                    ),
                ],
              ),
            ),
            if (!admin) ...[
              const SizedBox(height: 12),
              const NoticeBanner(
                message: 'الحظر متاح لأدمن البيت بس.',
                icon: Icons.lock_outline,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  final RouterDevice device;
  final bool admin;
  final bool busy;
  final VoidCallback? onToggle;
  final VoidCallback? onSchedule;
  const _DeviceRow({
    required this.device,
    required this.admin,
    required this.busy,
    this.onToggle,
    this.onSchedule,
  });

  @override
  Widget build(BuildContext context) {
    final ip = device.ipv4;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceHigh.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: device.blocked ? AppColors.red.withOpacity(0.5) : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: device.blocked
                      ? AppColors.red.withOpacity(0.15)
                      : AppColors.cyan.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  device.blocked ? Icons.block : Icons.wifi,
                  size: 19,
                  color: device.blocked ? AppColors.red : AppColors.cyan,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(device.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: kBody.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(
                      ip == null ? ltr(device.mac) : '${ltr(device.mac)}  ·  ${ltr(ip)}',
                      textDirection: TextDirection.ltr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: kMuted.copyWith(fontSize: 12, letterSpacing: 0.6),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (device.blocked)
                const Pill(text: 'محظور', color: AppColors.red, icon: Icons.block)
              else
                const Pill(text: 'متصل', color: AppColors.green),
            ],
          ),
          if (admin) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : onToggle,
                      icon: Icon(device.blocked ? Icons.lock_open : Icons.lock_outline,
                          size: 15,
                          color: device.blocked ? AppColors.green : AppColors.red),
                      label: Text(device.blocked ? 'رجّعه' : 'احظره',
                          style: TextStyle(
                              fontFamily: 'Almarai',
                              fontSize: 12,
                              color: device.blocked ? AppColors.green : AppColors.red)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                            color: (device.blocked ? AppColors.green : AppColors.red)
                                .withOpacity(0.45)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : onSchedule,
                      icon: const Icon(Icons.event_busy, size: 15, color: AppColors.violet),
                      label: const Text('جدول',
                          style: TextStyle(
                              fontFamily: 'Almarai', fontSize: 12, color: AppColors.violet)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: AppColors.violet.withOpacity(0.45)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
