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

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flauncher/custom_traversal_policy.dart';
import 'package:flauncher/database.dart';
import 'package:flauncher/providers/apps_service.dart';
import 'package:flauncher/providers/wallpaper_service.dart';
import 'package:flauncher/widgets/apps_grid.dart';
import 'package:flauncher/widgets/category_row.dart';
import 'package:flauncher/widgets/settings/settings_panel.dart';
import 'package:flauncher/widgets/meno_visuals.dart';
import 'package:flauncher/providers/settings_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class FLauncher extends StatefulWidget {
  @override
  State<FLauncher> createState() => _FLauncherState();
}

class _FLauncherState extends State<FLauncher> with WidgetsBindingObserver {
  Timer? _idleTimer;
  Timer? _weatherTimer;
  DateTime _lastInput=DateTime.now();
  bool _active=true;
  bool _ambient=false;
  bool _welcome=true;
  String? _weather;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    RawKeyboard.instance.addListener(_onKey);
    _idleTimer=Timer.periodic(const Duration(seconds:5),(_)=>_checkIdle());
    _weatherTimer=Timer.periodic(const Duration(minutes:20),(_)=>_refreshWeather());
    _refreshWeather();
  }
  void _onKey(RawKeyEvent event){_lastInput=DateTime.now();}
  void _touch(){_lastInput=DateTime.now();}
  Future<void> _refreshWeather() async {
    if(!mounted || !_active) return;
    final result=await fetchMenoWeather();
    if(mounted)setState(()=>_weather=result);
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state){
    _active=state==AppLifecycleState.resumed;
    if(_active){_touch();_refreshWeather();}
  }
  void _checkIdle(){
    if(!mounted || !_active || _ambient || _welcome || ModalRoute.of(context)?.isCurrent!=true) return;
    if(context.read<SettingsService>().menoAmbient && DateTime.now().difference(_lastInput)>=const Duration(minutes:5)){
      _showAmbient();
    }
  }
  Future<void> _showAmbient() async {
    if(_ambient || !mounted)return;
    _ambient=true;
    try{
      await Navigator.of(context).push(PageRouteBuilder<void>(
        pageBuilder:(_,__,___)=>MenoAmbient(weather:_weather),
        transitionDuration:const Duration(milliseconds:500),
        transitionsBuilder:(_,animation,__,child)=>FadeTransition(opacity:animation,child:child),
      ));
    }finally{_ambient=false;_touch();}
  }
  @override
  void dispose(){
    WidgetsBinding.instance.removeObserver(this);
    RawKeyboard.instance.removeListener(_onKey);
    _idleTimer?.cancel();
    _weatherTimer?.cancel();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final preferences=context.watch<SettingsService>();
    return Listener(
      onPointerDown:(_)=>_touch(),
      onPointerSignal:(_)=>_touch(),
      child:FocusTraversalGroup(
        policy: RowByRowTraversalPolicy(),
        child:Stack(fit:StackFit.expand,children:[
          Consumer<WallpaperService>(
            builder:(_,wallpaper,__) => wallpaper.wallpaperBytes!=null || preferences.gradientUuid!=null
                ? _wallpaper(context,wallpaper.wallpaperBytes,wallpaper.gradient.gradient)
                : const MenoBackdrop(),
          ),
          ExcludeFocus(excluding:_welcome,child:Scaffold(
            backgroundColor:Colors.transparent,
            appBar:_appBar(context),
            body:Padding(
              padding:const EdgeInsets.fromLTRB(24,0,24,14),
              child:Column(children:[
                Expanded(flex:5,child:Align(alignment:Alignment.centerLeft,child:SizedBox(width:MediaQuery.of(context).size.width*.65,child:MenoClock(weather:_weather ?? 'Tijuana · Clima no disponible')))),
                Expanded(flex:5,child:Container(
                  width:double.infinity,
                  padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),
                  decoration:BoxDecoration(color:const Color(0x24B6CFF0),borderRadius:BorderRadius.circular(22),border:Border.all(color:const Color(0x38B8D6FF))),
                  child:Consumer<AppsService>(
                    builder:(context,appsService,_)=>appsService.initialized
                      ? (appsService.loadError != null ? Center(child: Text('No se pudieron cargar las aplicaciones: '+appsService.loadError!)) : SingleChildScrollView(child:_categories(appsService.categoriesWithApps)))
                      : _emptyState(context),
                  ),
                )),
              ]),
            ),
          )),
          if(_welcome) Positioned.fill(child:MenoWelcome(sound:preferences.menoSound,onDone:(){if(mounted)setState(()=>_welcome=false);_touch();})),
        ]),
      ),
    );
  }

  Widget _categories(List<CategoryWithApps> categoriesWithApps) => Column(
        children: categoriesWithApps.map((categoryWithApps) {
          switch (categoryWithApps.category.type) {
            case CategoryType.row:
              return Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: CategoryRow(
                    key: Key(categoryWithApps.category.id.toString()),
                    category: categoryWithApps.category,
                    applications: categoryWithApps.applications),
              );
            case CategoryType.grid:
              return Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: AppsGrid(
                    key: Key(categoryWithApps.category.id.toString()),
                    category: categoryWithApps.category,
                    applications: categoryWithApps.applications),
              );
          }
        }).toList(),
      );

  AppBar _appBar(BuildContext context) => AppBar(
    title: const Text('MEÑO TV',style:TextStyle(color:ice,fontWeight:FontWeight.w400,letterSpacing:3,fontSize:15)),
    actions:[
      IconButton(tooltip:'Modo ambiental',icon:const Icon(Icons.nights_stay_outlined),onPressed:_showAmbient),
      IconButton(tooltip:'Ajustes',icon:const Icon(Icons.settings_outlined),onPressed:()=>showDialog(context:context,builder:(_)=>SettingsPanel())),
      const SizedBox(width:16),
    ],
  );

  Widget _wallpaper(BuildContext context, Uint8List? wallpaperImage, Gradient gradient) => wallpaperImage != null
      ? Image.memory(
          wallpaperImage,
          key: Key("background"),
          fit: BoxFit.cover,
          height: window.physicalSize.height,
          width: window.physicalSize.width,
        )
      : Container(key: Key("background"), decoration: BoxDecoration(gradient: gradient));

  Widget _emptyState(BuildContext context) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text("Loading...", style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      );
}
