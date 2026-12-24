import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'l10n/app_localizations.dart';
import 'models/models.dart';
import 'utils/theme.dart';
import 'services/dose_service.dart';
import 'services/locale_provider.dart';
import 'services/notification_service.dart';
import 'screens/main_nav.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  Hive.registerAdapter(MedicineAdapter());
  Hive.registerAdapter(PrescriptionAdapter());
  Hive.registerAdapter(ReportAdapter());
  Hive.registerAdapter(DoseLogAdapter());
  await Hive.openBox<Medicine>('medicines');
  await Hive.openBox<Prescription>('prescriptions');
  await Hive.openBox<Report>('reports');
  await Hive.openBox<DoseLog>('dose_logs');
  await Hive.openBox('settings');
  await DoseService().sync();
  await NotificationService().init();
  await NotificationService().scheduleAllMedicines();
  runApp(
    ChangeNotifierProvider(
      create: (_) => LocaleProvider(),
      child: const MedTrackerApp(),
    ),
  );
}

class MedTrackerApp extends StatelessWidget {
  const MedTrackerApp({super.key});
  @override
  Widget build(BuildContext context) {
    final localeProvider = context.watch<LocaleProvider>();
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context)?.appName ?? 'Mediary',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      locale: localeProvider.locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const MainNav(),
    );
  }
}
