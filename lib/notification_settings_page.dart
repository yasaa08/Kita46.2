import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'prayer_notification_service.dart';
import 'app_settings.dart';

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  _NotificationSettingsPageState createState() => _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  final AppSettings _settings = AppSettings();

  Color get sageColor => _settings.sageColor;
  Color get surfaceColor => _settings.surfaceColor;
  Color get bgColor => _settings.bgColor;
  Color get textColor => _settings.textColor;

  final PrayerNotificationService _service = PrayerNotificationService();

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onServiceChanged);
    _service.addListener(_onServiceChanged);
    _service.loadSettings();
  }

  @override
  void dispose() {
    _settings.removeListener(_onServiceChanged);
    _service.removeListener(_onServiceChanged);
    super.dispose();
  }

  void _onServiceChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final onSageColor = _settings.isDarkMode ? const Color(0xFF1A1C19) : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: surfaceColor,
        title: Text('Pengaturan Notifikasi', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: Icon(Icons.close, color: textColor),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: surfaceColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: textColor.withOpacity(0.06)),
            ),
            child: SwitchListTile(
              title: Text('Aktifkan Notifikasi', style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
              subtitle: Text('Terima pengingat waktu sholat', style: TextStyle(color: textColor.withValues(alpha: 0.6))),
              value: _service.notificationsEnabled,
              activeThumbColor: sageColor,
              onChanged: (val) {
                AppHaptics.light();
                _service.setNotificationsEnabled(val);
              },
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: surfaceColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: textColor.withOpacity(0.06)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.notifications_active, color: sageColor),
                      const SizedBox(width: 8),
                      Text('Pengingat Sebelum Adzan', style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Notifikasi dikirim H-berapa menit', style: TextStyle(color: textColor.withOpacity(0.6))),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [0, 5, 10, 15, 20, 30].map((minutes) {
                      bool isSelected = _service.reminderMinutesBefore == minutes;
                      String label = minutes == 0 ? 'Off' : '${minutes}m';
                      return ChoiceChip(
                        label: Text(label, style: TextStyle(color: isSelected ? onSageColor : textColor)),
                        selected: isSelected,
                        selectedColor: sageColor,
                        backgroundColor: surfaceColor,
                        shape: RoundedRectangleBorder(
                          side: BorderSide(color: isSelected ? sageColor : textColor.withOpacity(0.12)),
                          borderRadius: BorderRadius.circular(8)
                        ),
                        onSelected: _service.notificationsEnabled ? (selected) {
                          if (selected) {
                            AppHaptics.light();
                            _service.setReminderMinutes(minutes);
                          }
                        } : null,
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _service.reminderMinutesBefore == 0 
                        ? 'Pengingat sebelum adzan dimatikan'
                        : 'Pengingat dikirim ${_service.reminderMinutesBefore} menit sebelum waktu sholat',
                    style: TextStyle(color: sageColor, fontSize: 12),
                  )
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('SHOLAT FARDHU', style: TextStyle(color: sageColor, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Card(
            color: surfaceColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: textColor.withOpacity(0.06)),
            ),
            child: Column(
              children: _service.enabledPrayers.keys.map((prayer) {
                return SwitchListTile(
                  title: Text(prayer, style: TextStyle(color: textColor)),
                  value: _service.enabledPrayers[prayer] ?? true,
                  activeColor: sageColor,
                  onChanged: _service.notificationsEnabled ? (val) {
                    AppHaptics.light();
                    _service.setPrayerEnabled(prayer, val);
                  } : null,
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
