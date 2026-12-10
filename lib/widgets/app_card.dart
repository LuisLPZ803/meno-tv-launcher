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

import 'package:flauncher/database.dart';
import 'package:flauncher/providers/apps_service.dart';
import 'package:flauncher/providers/settings_service.dart';
import 'package:flauncher/widgets/application_info_panel.dart';
import 'package:flauncher/widgets/focus_keyboard_listener.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

const _validationKeys = [LogicalKeyboardKey.select, LogicalKeyboardKey.enter, LogicalKeyboardKey.gameButtonA];

class AppCard extends StatefulWidget {
  final Category category;
  final App application;
  final bool autofocus;
  final void Function(AxisDirection) onMove;
  final VoidCallback onMoveEnd;

  AppCard({
    Key? key,
    required this.category,
    required this.application,
    required this.autofocus,
    required this.onMove,
    required this.onMoveEnd,
  }) : super(key: key);

  @override
  _AppCardState createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _moving = false;
  MemoryImage? _imageProvider;
  ImageProvider _cachedMemoryImage(Uint8List bytes) {
    if (!listEquals(bytes, _imageProvider?.bytes)) {
      _imageProvider = MemoryImage(bytes);
    }
    return _imageProvider!;
  }

  @override
  Widget build(BuildContext context) => FocusKeyboardListener(
    onPressed:(key)=>_onPressed(context,key),
    onLongPress:(key)=>_onLongPress(context,key),
    builder:(context){
      final focused=Focus.of(context).hasFocus;
      final glow=context.watch<SettingsService>().appHighlightAnimationEnabled;
      final bytes=widget.application.icon ?? widget.application.banner;
      return AspectRatio(
        aspectRatio:16/9,
        child:AnimatedContainer(
          duration:const Duration(milliseconds:180),
          curve:Curves.easeOut,
          transformAlignment:Alignment.center,
          transform:_scaleTransform(context),
          decoration:BoxDecoration(
            color:const Color(0xC9171C24),
            borderRadius:BorderRadius.circular(13),
            border:Border.all(color:focused?const Color(0xFF63B4FF):const Color(0x445B6779),width:focused?2:1),
            boxShadow:focused && glow?[const BoxShadow(color:Color(0x99398FFF),blurRadius:17,spreadRadius:1)]:[],
          ),
          child:Material(
            color:Colors.transparent,
            borderRadius:BorderRadius.circular(13),
            clipBehavior:Clip.antiAlias,
            child:Stack(fit:StackFit.expand,children:[
              InkWell(
                autofocus:widget.autofocus,
                focusColor:Colors.transparent,
                onTap:()=>_onPressed(context,LogicalKeyboardKey.select),
                onLongPress:()=>_onLongPress(context,null),
                child:Padding(
                  padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),
                  child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
                    Expanded(child:bytes==null?const Icon(Icons.apps,color:Colors.white70):ColorFiltered(
                      colorFilter:const ColorFilter.matrix(<double>[
                        .2126,.7152,.0722,0,0,
                        .2126,.7152,.0722,0,0,
                        .2126,.7152,.0722,0,0,
                        0,0,0,1,0,
                      ]),
                      child:Image(image:_cachedMemoryImage(bytes),fit:BoxFit.contain),
                    )),
                    const SizedBox(height:3),
                    Text(widget.application.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Color(0xFFEAF4FF),fontSize:12)),
                  ]),
                ),
              ),
              if(_moving)..._arrows(),
            ]),
          ),
        ),
      );
    },
  );

  Matrix4 _scaleTransform(BuildContext context) {
    final scale = _moving
        ? 1.0
        : Focus.of(context).hasFocus
            ? 1.1
            : 1.0;
    return Matrix4.diagonal3Values(scale, scale, 1.0);
  }

  List<Widget> _arrows() => [
        _arrow(Alignment.centerLeft, Icons.keyboard_arrow_left),
        _arrow(Alignment.topCenter, Icons.keyboard_arrow_up),
        _arrow(Alignment.bottomCenter, Icons.keyboard_arrow_down),
        _arrow(Alignment.centerRight, Icons.keyboard_arrow_right),
      ];

  Widget _arrow(Alignment alignment, IconData icon) => Align(
        alignment: alignment,
        child: Padding(
          padding: EdgeInsets.all(4),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(context).primaryColor.withOpacity(0.8),
            ),
            child: Icon(
              icon,
              size: 16,
            ),
          ),
        ),
      );

  KeyEventResult _onPressed(BuildContext context, LogicalKeyboardKey? key) {
    if (_moving) {
      WidgetsBinding.instance.addPostFrameCallback((_) => Scrollable.ensureVisible(context,
          alignment: 0.1, duration: Duration(milliseconds: 100), curve: Curves.easeInOut));
      if (key == LogicalKeyboardKey.arrowLeft) {
        widget.onMove(AxisDirection.left);
      } else if (key == LogicalKeyboardKey.arrowUp) {
        widget.onMove(AxisDirection.up);
      } else if (key == LogicalKeyboardKey.arrowRight) {
        widget.onMove(AxisDirection.right);
      } else if (key == LogicalKeyboardKey.arrowDown) {
        widget.onMove(AxisDirection.down);
      } else if (_validationKeys.contains(key)) {
        setState(() => _moving = false);
        widget.onMoveEnd();
      }
      return KeyEventResult.handled;
    } else if (_validationKeys.contains(key)) {
      context.read<AppsService>().launchApp(widget.application);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _onLongPress(BuildContext context, LogicalKeyboardKey? key) {
    if (!_moving && (key == null || longPressableKeys.contains(key))) {
      _showPanel(context);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _showPanel(BuildContext context) async {
    final result = await showDialog<ApplicationInfoPanelResult>(
      context: context,
      builder: (context) => ApplicationInfoPanel(
        category: widget.category,
        application: widget.application,
      ),
    );
    if (result == ApplicationInfoPanelResult.reorderApp) {
      setState(() => _moving = true);
    }
  }
}
