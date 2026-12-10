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
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flauncher/providers/settings_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

const ice = Color(0xFFEAF4FF);
const electric = Color(0xFF398FFF);

class MenoClock extends StatefulWidget {
  final bool ambient;
  final String? weather;
  const MenoClock({Key? key, this.ambient = false, this.weather}) : super(key: key);
  @override
  State<MenoClock> createState() => _MenoClockState();
}

class _MenoClockState extends State<MenoClock> {
  late Timer _timer;
  DateTime _now = DateTime.now();
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      if (mounted && (now.minute != _now.minute || now.hour != _now.hour || now.day != _now.day)) {
        setState(() => _now = now);
      }
    });
  }
  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final hour24 = context.watch<SettingsService>().use24HourTimeFormat;
    const days = ['Lunes','Martes','Miércoles','Jueves','Viernes','Sábado','Domingo'];
    const months = ['enero','febrero','marzo','abril','mayo','junio','julio','agosto','septiembre','octubre','noviembre','diciembre'];
    final date = days[_now.weekday-1] + ', ' + _now.day.toString() + ' de ' + months[_now.month-1];
    final greeting = _now.hour < 12 ? 'Buenos días' : _now.hour < 19 ? 'Buenas tardes' : 'Buenas noches';
    final time = hour24 ? DateFormat.Hm().format(_now) : DateFormat.jm().format(_now);
    return LayoutBuilder(builder: (context, bounds) {
      final fontSize = math.min(bounds.maxHeight * .52, bounds.maxWidth * .17).clamp(32.0, 148.0).toDouble();
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: widget.ambient ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (!widget.ambient) Text(greeting, style: const TextStyle(color: ice, fontSize: 16, letterSpacing: .8)),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(time, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w200, height: 1.0, letterSpacing: -2, color: ice, shadows: const [Shadow(color: Colors.black87, blurRadius: 12)])))),
          const SizedBox(height: 5),
          Text(date, style: const TextStyle(color: ice, fontSize: 15)),
          if (widget.weather != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text(widget.weather!, style: const TextStyle(color: Color(0xFFB5CDE6), fontSize: 13))),
        ],
      );
    });
  }
}

Future<String?> fetchMenoWeather() async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {'latitude':'32.5149','longitude':'-117.0382','current':'temperature_2m,weather_code','timezone':'America/Tijuana'});
    final request = await client.getUrl(uri).timeout(const Duration(seconds: 10));
    final response = await request.close().timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return null;
    final body = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 10));
    final data = jsonDecode(body)['current'] as Map<String, dynamic>;
    final t = (data['temperature_2m'] as num).round();
    final code = (data['weather_code'] as num).toInt();
    final description = code == 0 ? 'Despejado' : code <= 2 ? 'Parcialmente nublado' : code == 3 ? 'Nublado' : code <= 48 ? 'Niebla' : code >= 95 ? 'Tormenta' : (code >= 71 && code <= 77 || code >= 85 && code <= 86) ? 'Nieve' : 'Lluvia';
    return 'Tijuana · ' + t.toString() + ' °C · ' + description;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

class MenoBackdrop extends StatefulWidget {
  final bool cosmic;
  final bool animated;
  final int variant;
  const MenoBackdrop({Key? key, this.cosmic = false, this.animated = false, this.variant = 0}) : super(key: key);
  @override
  State<MenoBackdrop> createState() => _MenoBackdropState();
}

class _MenoBackdropState extends State<MenoBackdrop> with SingleTickerProviderStateMixin {
  late AnimationController _motion;
  @override
  void initState() {
    super.initState();
    _motion = AnimationController(vsync: this, duration: const Duration(seconds: 36));
    if (widget.animated) _motion.repeat();
  }
  @override
  void didUpdateWidget(MenoBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animated != oldWidget.animated) {
      if (widget.animated) { _motion.repeat(); } else { _motion.stop(); }
    }
  }
  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    builder: (_, __) => CustomPaint(painter: _BackdropPainter(widget.cosmic, widget.variant, _motion.value), child: const SizedBox.expand()),
  );
}

class _BackdropPainter extends CustomPainter {
  final bool cosmic;
  final int variant;
  final double phase;
  _BackdropPainter(this.cosmic, this.variant, this.phase);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    final rect = Offset.zero & size;
    final blue = [const Color(0xFF1E477E),const Color(0xFF25436D),const Color(0xFF123F58)][variant % 3];
    final angle = phase * 2 * math.pi;
    canvas.drawRect(rect, Paint()..shader = RadialGradient(
      center: cosmic ? Alignment(.35 + .16*math.sin(angle), -.15) : const Alignment(.65,-.4),
      radius: 1.0, colors: [blue, const Color(0xFF09172B), const Color(0xFF020408)], stops: const [0,.5,1],
    ).createShader(rect));
    final rng = math.Random(42 + variant);
    for (int i=0; i<90; i++) {
      final x=rng.nextDouble()*w, y=rng.nextDouble()*h*.78;
      final glow = .18 + .52*rng.nextDouble();
      canvas.drawCircle(Offset(x,y), i%13==0 ? 1.1 : .5, Paint()..color=ice.withOpacity(glow));
    }
    if (cosmic) {
      for (int i=0; i<12; i++) {
        final x = w*(.12+i*.075+.025*math.sin(angle+i));
        final y = h*(.46+.12*math.sin(i*.8+angle));
        final r = w*.12;
        final cloud = Rect.fromCircle(center: Offset(x,y), radius:r);
        canvas.save();
        canvas.translate(x,y);
        canvas.scale(1,.42);
        canvas.translate(-x,-y);
        canvas.drawCircle(Offset(x,y),r,Paint()..shader=RadialGradient(colors:[blue.withOpacity(.42),blue.withOpacity(0)]).createShader(cloud));
        canvas.restore();
      }
      final bolt = Path()..moveTo(w*.79,h*.15)..lineTo(w*.72,h*.35)..lineTo(w*.77,h*.34)..lineTo(w*.68,h*.58);
      canvas.drawPath(bolt, Paint()..style=PaintingStyle.stroke..strokeWidth=1.2..color=ice.withOpacity(.13+.12*math.sin(angle)*math.sin(angle)));
    } else {
      canvas.drawCircle(Offset(w*.81,h*.23), h*.12, Paint()..color=ice.withOpacity(.10));
      final building = Path()..moveTo(w*.59,h*.89)..lineTo(w*.59,h*.48)..lineTo(w*.625,h*.39)..lineTo(w*.66,h*.48)..lineTo(w*.66,h*.29)..lineTo(w*.69,h*.14)..lineTo(w*.72,h*.29)..lineTo(w*.72,h*.48)..lineTo(w*.76,h*.40)..lineTo(w*.80,h*.48)..lineTo(w*.80,h*.24)..lineTo(w*.83,h*.05)..lineTo(w*.86,h*.24)..lineTo(w*.86,h*.48)..lineTo(w*.90,h*.38)..lineTo(w*.94,h*.48)..lineTo(w*.94,h*.89)..close();
      canvas.drawPath(building,Paint()..color=const Color(0xFF050B16));
      canvas.drawPath(building,Paint()..style=PaintingStyle.stroke..strokeWidth=1..color=const Color(0xFF223B59));
      for (final x in [.69,.83,.90]) {
        final px=w*x;
        final arch=Path()..moveTo(px-w*.012,h*.77)..lineTo(px-w*.012,h*.57)..quadraticBezierTo(px,h*.49,px+w*.012,h*.57)..lineTo(px+w*.012,h*.77)..close();
        canvas.drawPath(arch, Paint()..color=const Color(0xFF132D4D));
      }
      canvas.drawCircle(Offset(w*.83,h*.45), h*.038,Paint()..color=const Color(0xFF27466B));
      for(int i=0;i<8;i++){
        final a=i*math.pi/4;
        canvas.drawLine(Offset(w*.83,h*.45),Offset(w*.83+math.cos(a)*h*.038,h*.45+math.sin(a)*h*.038),Paint()..color=const Color(0xFF06101D));
      }
    }
    canvas.drawRect(rect,Paint()..shader=const LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.transparent,Colors.transparent,Color(0xDD000000)],stops:[0,.55,1]).createShader(rect));
  }
  @override
  bool shouldRepaint(_BackdropPainter old) => old.cosmic!=cosmic || old.variant!=variant || old.phase!=phase;
}

class MenoAmbient extends StatefulWidget {
  final String? weather;
  const MenoAmbient({Key? key, this.weather}) : super(key:key);
  @override
  State<MenoAmbient> createState()=>_MenoAmbientState();
}
class _MenoAmbientState extends State<MenoAmbient> {
  int _variant=0;
  late Timer _rotation;
  bool _closing=false;
  @override
  void initState(){
    super.initState();
    _rotation=Timer.periodic(const Duration(minutes:10),(_){if(mounted)setState(()=>_variant=(_variant+1)%3);});
  }
  @override
  void dispose(){_rotation.cancel();super.dispose();}
  void _close(){
    if(!_closing && mounted){_closing=true;Navigator.of(context).pop();}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    backgroundColor: Colors.black,
    body: Focus(
      autofocus:true,
      onKey:(_,event){if(event is RawKeyDownEvent){_close();}return KeyEventResult.handled;},
      child: GestureDetector(
        behavior:HitTestBehavior.opaque,onTap:_close,
        child: Stack(fit:StackFit.expand,children:[
          AnimatedSwitcher(
            duration:const Duration(seconds:2),
            child:MenoBackdrop(key:ValueKey(_variant),cosmic:true,animated:context.watch<SettingsService>().menoMotion,variant:_variant),
          ),
          Align(alignment: const Alignment(0,-.12),child:SizedBox(width:MediaQuery.of(context).size.width*.7,height:MediaQuery.of(context).size.height*.47,child:MenoClock(ambient:true,weather:widget.weather))),
          const Positioned(bottom:22,left:0,right:0,child:Text('MEÑO TV',textAlign:TextAlign.center,style:TextStyle(color:Color(0xFF8395AE),letterSpacing:4,fontSize:12))),
        ]),
      ),
    ),
  );
}

class MenoWelcome extends StatefulWidget {
  final VoidCallback onDone;
  final bool sound;
  const MenoWelcome({Key? key,required this.onDone,required this.sound}):super(key:key);
  @override
  State<MenoWelcome> createState()=>_MenoWelcomeState();
}
class _MenoWelcomeState extends State<MenoWelcome> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _soundTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 4))
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) widget.onDone();
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    precacheImage(const AssetImage('assets/meno_logo.webp'), context).whenComplete(() {
      if (!mounted) return;
      _controller.forward();
      if (widget.sound) {
        _soundTimer = Timer(const Duration(milliseconds: 450), _playSound);
      }
    });
  }

  Future<void> _playSound() async {
    if (!mounted) return;
    try {
      final result = await const MethodChannel('me.efesser.flauncher/method').invokeMapMethod<String, dynamic>('menoWelcomeSound');
      debugPrint('Meño TV welcome audio status: $result');
    } catch (error) {
      debugPrint('Meño TV welcome audio: $error');
    }
  }

  @override
  void dispose() {
    _soundTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  double _part(double t, double start, double end) =>
      ((t-start)/(end-start)).clamp(0.0,1.0).toDouble();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      child: LayoutBuilder(builder: (context, bounds) {
        final size = math.min(bounds.maxHeight * .55, bounds.maxWidth * .42);
        return AnimatedBuilder(
          animation: _controller,
          builder: (_, __) {
            final t = _controller.value;
            final reveal = Curves.easeOut.transform(_part(t,.16,.57));
            final light = math.sin(math.pi * _part(t,.03,.29)).clamp(0.0,1.0).toDouble();
            final halo = Curves.easeOut.transform(_part(t,.42,.72));
            final title = Curves.easeOut.transform(_part(t,.67,.85));
            final fade = 1 - Curves.easeIn.transform(_part(t,.90,1));
            final glitch = t > .46 && t < .67
                ? math.sin((t-.46)*105) * math.sin(math.pi*_part(t,.46,.67))
                : 0.0;
            final logo = Image.asset('assets/meno_logo.webp', fit:BoxFit.contain,
                width:size,height:size,filterQuality:FilterQuality.medium);
            return Opacity(
              opacity:fade,
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children:[
                  SizedBox(width:size,height:size,child:Stack(alignment:Alignment.center,children:[
                    if(light>0) Container(width:8+light*22,height:8+light*22,decoration:BoxDecoration(
                      shape:BoxShape.circle,color:electric.withOpacity(light),
                      boxShadow:[BoxShadow(color:electric.withOpacity(light*.8),blurRadius:28,spreadRadius:8)])),
                    Opacity(opacity:reveal,child:Transform.scale(scale:.72+.28*reveal,
                      child:Stack(fit:StackFit.expand,children:[
                        logo,
                        if(glitch.abs()>.12) ...[
                          ClipRect(clipper:const _MenoBand(.23,.35),child:Transform.translate(offset:Offset(glitch*size*.035,0),child:logo)),
                          ClipRect(clipper:const _MenoBand(.57,.64),child:Transform.translate(offset:Offset(-glitch*size*.045,0),child:logo)),
                        ],
                        IgnorePointer(child:Container(decoration:BoxDecoration(
                          gradient:RadialGradient(radius:.7,colors:[Colors.transparent,Colors.transparent,Colors.black.withOpacity(.90)],stops:const [0,.65,1]),
                        ))),
                      ]),
                    )),
                    if(halo>0) IgnorePointer(child:Opacity(opacity:halo*.65,child:Container(
                      width:size*.92,height:size*.92,
                      decoration:BoxDecoration(shape:BoxShape.circle,
                        boxShadow:[BoxShadow(color:electric.withOpacity(.28),blurRadius:30,spreadRadius:3)],
                        border:Border.all(color:electric.withOpacity(.50),width:1.4)),
                    ))),
                  ])),
                  SizedBox(height:bounds.maxHeight*.035),
                  Opacity(opacity:title,child:Transform.translate(
                    offset:Offset(0,10*(1-title)),
                    child:Text('MEÑO TV',style:TextStyle(
                      color:ice,fontSize:(bounds.maxHeight*.065).clamp(18.0,36.0).toDouble(),
                      fontWeight:FontWeight.w300,letterSpacing:8,
                      decoration:TextDecoration.none,
                      shadows:[Shadow(color:electric.withOpacity(.55),blurRadius:14)],
                    )),
                  )),
                ]),
              ),
            );
          },
        );
      }),
    );
  }
}

class _MenoBand extends CustomClipper<Rect> {
  final double top;
  final double bottom;
  const _MenoBand(this.top,this.bottom);
  @override
  Rect getClip(Size size) => Rect.fromLTRB(0,size.height*top,size.width,size.height*bottom);
  @override
  bool shouldReclip(_MenoBand oldClipper) => oldClipper.top!=top || oldClipper.bottom!=bottom;
}
