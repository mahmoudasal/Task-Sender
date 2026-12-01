import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'core/di/injection.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/presentation/onboarding_page.dart';
import 'features/schedule/presentation/pages/my_groups_page.dart';
import 'features/settings/domain/entities/app_settings.dart';
import 'features/settings/presentation/cubit/settings_cubit.dart';
import 'features/settings/presentation/cubit/settings_state.dart';

class TaskSenderApp extends StatelessWidget {
  const TaskSenderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: getIt<SettingsCubit>(),
      child: BlocSelector<SettingsCubit, SettingsState, AppThemePreference>(
        selector: (state) => switch (state) {
          SettingsLoaded(:final settings) => settings.theme,
          SettingsInitial() => AppThemePreference.system,
        },
        builder: (context, theme) => MaterialApp(
          title: 'Task Sender',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: switch (theme) {
            AppThemePreference.system => ThemeMode.system,
            AppThemePreference.light => ThemeMode.light,
            AppThemePreference.dark => ThemeMode.dark,
          },
          home: context.read<SettingsCubit>().settings.onboardingDone
              ? const MyGroupsPage()
              : const OnboardingPage(),
        ),
      ),
    );
  }
}
