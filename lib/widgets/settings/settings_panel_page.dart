/*
 * FLauncher
 * Copyright (C) 2021  Étienne Fesser
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

import 'package:flauncher/providers/apps_service.dart';
import 'package:flauncher/providers/settings_service.dart';
import 'package:flauncher/widgets/ensure_visible.dart';
import 'package:flauncher/widgets/settings/applications_panel_page.dart';
import 'package:flauncher/widgets/settings/categories_panel_page.dart';
import 'package:flauncher/widgets/settings/flauncher_about_dialog.dart';
import 'package:flauncher/widgets/settings/wallpaper_panel_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

class SettingsPanelPage extends StatelessWidget {
  static const String routeName = "settings_panel";

  @override
  Widget build(BuildContext context) => Consumer<SettingsService>(
        builder: (context, settingsService, __) => SingleChildScrollView(
          child: Column(
            children: [
              Text("Ajustes · Meño TV", style: Theme.of(context).textTheme.titleLarge),
              Divider(),
              EnsureVisible(
                alignment: 0.5,
                child: TextButton(
                  child: Row(
                    children: [
                      Icon(Icons.apps),
                      Container(width: 8),
                      Text("Applications", style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                  onPressed: () => Navigator.of(context).pushNamed(ApplicationsPanelPage.routeName),
                ),
              ),
              TextButton(
                child: Row(
                  children: [
                    Icon(Icons.category),
                    Container(width: 8),
                    Text("Categories", style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
                onPressed: () => Navigator.of(context).pushNamed(CategoriesPanelPage.routeName),
              ),
              TextButton(
                child: Row(
                  children: [
                    Icon(Icons.wallpaper_outlined),
                    Container(width: 8),
                    Text("Wallpaper", style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
                onPressed: () => Navigator.of(context).pushNamed(WallpaperPanelPage.routeName),
              ),
              Divider(),
              TextButton(
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined),
                    Container(width: 8),
                    Text("Android settings", style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
                onPressed: () => context.read<AppsService>().openSettings(),
              ),
              Divider(),
              SwitchListTile(
                value:settingsService.menoAmbient,
                onChanged:settingsService.setMenoAmbient,
                title:const Text('Modo ambiental automático'),
                subtitle:const Text('Cosmic Storm · 5 minutos · rotación cada 10 min'),
              ),
              SwitchListTile(
                value:settingsService.menoMotion,
                onChanged:settingsService.setMenoMotion,
                title:const Text('Fondos ambientales animados'),
              ),
              SwitchListTile(
                value:settingsService.menoSound,
                onChanged:settingsService.setMenoSound,
                title:const Text('Sonido de bienvenida'),
              ),
              TextButton.icon(
                icon: const Icon(Icons.volume_up_outlined),
                label: const Text('Probar sonido de bienvenida'),
                onPressed: () async {
                  String message;
                  try {
                    final result = await const MethodChannel('me.efesser.flauncher/method')
                        .invokeMapMethod<String, dynamic>('menoWelcomeSound');
                    if (result == null) {
                      message = 'No se recibió respuesta del reproductor.';
                    } else {
                      final started = result['started'] == true;
                      final muted = result['muted'] == true || result['volume'] == 0;
                      message = (started ? 'Android inició la reproducción.' : 'No se pudo iniciar el audio.') +
                          '\nVolumen multimedia: ${result['volume']}/${result['maxVolume']}' +
                          (muted ? '\nEl volumen multimedia está silenciado.' : '') +
                          (result['error'] != null ? '\nError: ${result['error']}' : '') +
                          '\nSi no lo escuchas, verifica la salida Bluetooth o altavoces.';
                    }
                  } catch (error) {
                    message = 'Error al probar el audio: ${error.runtimeType}';
                  }
                  if (!context.mounted) return;
                  showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
                    title: const Text('Prueba de sonido'),
                    content: Text(message),
                    actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(),
                      child: const Text('Cerrar'))],
                  ));
                },
              ),
              Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.symmetric(horizontal: 8),
                value: settingsService.use24HourTimeFormat,
                onChanged: (value) => settingsService.setUse24HourTimeFormat(value),
                title: Text("Use 24-hour time format"),
                dense: true,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.symmetric(horizontal: 8),
                value: settingsService.appHighlightAnimationEnabled,
                onChanged: (value) => settingsService.setAppHighlightAnimationEnabled(value),
                title: Text("Resplandor azul al seleccionar"),
                dense: true,
              ),
              Divider(),
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text('Inicio local · Sin analíticas ni informes remotos.'),
              ),
              Divider(),
              TextButton(
                child: Row(
                  children: [
                    Icon(Icons.info_outline),
                    Container(width: 8),
                    Text("About FLauncher", style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => FutureBuilder<PackageInfo>(
                    future: PackageInfo.fromPlatform(),
                    builder: (context, snapshot) => snapshot.connectionState == ConnectionState.done
                        ? FLauncherAboutDialog(packageInfo: snapshot.data!)
                        : Container(),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
